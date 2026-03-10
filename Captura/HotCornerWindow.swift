//
//  HotCornerWindow.swift
//  Captura
//
//  Created by Bryan Arambula on 3/9/26.
//

import AppKit
import SwiftUI

class ShelfPanel: NSPanel {
    init(contentRect: NSRect) {
        super.init(
            contentRect: contentRect,
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        level = .floating
        backgroundColor = .clear
        isOpaque = false
        hasShadow = false
        collectionBehavior = [.stationary, .canJoinAllSpaces, .fullScreenAuxiliary]
        isMovableByWindowBackground = false
        hidesOnDeactivate = false
    }

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }
}

class HotCornerWindow: NSObject {

    private enum Metrics {
        static let hitZoneSize: CGFloat = 20
        static let panelWidth: CGFloat = 420
        static let panelHeight: CGFloat = 180
        static let animationDuration: TimeInterval = 0.25
        static let dismissDelay: TimeInterval = 0.75
    }

    private var panel: ShelfPanel!
    private var hitZoneWindow: NSWindow!
    private var globalMonitor: Any?
    private var localMonitor: Any?
    private var dismissTimer: Timer?
    private var isPanelVisible = false
    private let screenshotWatcher: ScreenshotWatcher

    init(screenshotWatcher: ScreenshotWatcher) {
        self.screenshotWatcher = screenshotWatcher
        super.init()
        setupPanel()
        setupHitZoneWindow()
        startMouseMonitoring()
        observeScreenChanges()
    }

    deinit {
        if let monitor = globalMonitor {
            NSEvent.removeMonitor(monitor)
        }
        if let monitor = localMonitor {
            NSEvent.removeMonitor(monitor)
        }
        dismissTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
    }

    // MARK: - Setup

    private func setupPanel() {
        panel = ShelfPanel(contentRect: panelFrame())
        panel.alphaValue = 0
        panel.orderOut(nil)

        let hostingView = NSHostingView(rootView: ShelfPanelView(screenshotWatcher: screenshotWatcher))
        hostingView.frame = panel.contentView?.bounds ?? .zero
        hostingView.autoresizingMask = [.width, .height]
        panel.contentView?.addSubview(hostingView)
    }

    private func setupHitZoneWindow() {
        hitZoneWindow = NSWindow(
            contentRect: hitZoneFrame(),
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        hitZoneWindow.level = .floating
        hitZoneWindow.backgroundColor = .clear
        hitZoneWindow.isOpaque = false
        hitZoneWindow.hasShadow = false
        hitZoneWindow.ignoresMouseEvents = true
        hitZoneWindow.collectionBehavior = [.stationary, .canJoinAllSpaces, .fullScreenAuxiliary]
        hitZoneWindow.hidesOnDeactivate = false
        hitZoneWindow.orderFront(nil)
    }

    // MARK: - Geometry

    private func screenForCursor() -> NSScreen {
        let mouseLocation = NSEvent.mouseLocation
        return NSScreen.screens.first { $0.frame.contains(mouseLocation) }
            ?? NSScreen.main
            ?? NSScreen.screens.first!
    }

    private func panelFrame() -> NSRect {
        let screen = screenForCursor()
        let visible = screen.visibleFrame
        return NSRect(
            x: visible.maxX - Metrics.panelWidth,
            y: visible.minY,
            width: Metrics.panelWidth,
            height: Metrics.panelHeight
        )
    }

    private func hitZoneFrame() -> NSRect {
        let screen = screenForCursor()
        return NSRect(
            x: screen.frame.maxX - Metrics.hitZoneSize,
            y: screen.frame.minY,
            width: Metrics.hitZoneSize,
            height: Metrics.hitZoneSize
        )
    }

    private func retentionZone() -> NSRect {
        hitZoneFrame().union(panelFrame())
    }

    // MARK: - Mouse Monitoring

    private func startMouseMonitoring() {
        globalMonitor = NSEvent.addGlobalMonitorForEvents(matching: .mouseMoved) { [weak self] _ in
            self?.handleMouseMoved()
        }
        localMonitor = NSEvent.addLocalMonitorForEvents(matching: .mouseMoved) { [weak self] event in
            self?.handleMouseMoved()
            return event
        }
    }

    private func handleMouseMoved() {
        let location = NSEvent.mouseLocation

        // Reposition hit zone to current screen
        let currentHitZone = hitZoneFrame()
        if hitZoneWindow.frame != currentHitZone {
            hitZoneWindow.setFrame(currentHitZone, display: false)
        }

        let inHitZone = currentHitZone.contains(location)
        let inRetentionZone = retentionZone().contains(location)

        if inHitZone && !isPanelVisible {
            cancelDismissTimer()
            showPanel()
        } else if isPanelVisible && !inRetentionZone {
            startDismissTimer()
        } else if isPanelVisible && inRetentionZone {
            cancelDismissTimer()
        }
    }

    // MARK: - Dismiss Timer

    private func startDismissTimer() {
        guard dismissTimer == nil else { return }
        dismissTimer = Timer.scheduledTimer(withTimeInterval: Metrics.dismissDelay, repeats: false) { [weak self] _ in
            self?.hidePanel()
        }
    }

    private func cancelDismissTimer() {
        dismissTimer?.invalidate()
        dismissTimer = nil
    }

    // MARK: - Show / Hide

    private func showPanel() {
        guard !isPanelVisible else { return }
        isPanelVisible = true

        let finalFrame = panelFrame()
        var startFrame = finalFrame
        startFrame.origin.y -= 20

        panel.setFrame(startFrame, display: false)
        panel.alphaValue = 0
        panel.orderFront(nil)

        NSAnimationContext.runAnimationGroup { context in
            context.duration = Metrics.animationDuration
            context.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().setFrame(finalFrame, display: false)
            panel.animator().alphaValue = 1
        }
    }

    private func hidePanel() {
        guard isPanelVisible else { return }

        var targetFrame = panelFrame()
        targetFrame.origin.y -= 20

        NSAnimationContext.runAnimationGroup({ context in
            context.duration = Metrics.animationDuration
            context.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().setFrame(targetFrame, display: false)
            panel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            self?.panel.orderOut(nil)
            self?.isPanelVisible = false
            self?.cancelDismissTimer()
        })
    }

    // MARK: - Screen Changes

    private func observeScreenChanges() {
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(screenParametersChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
    }

    @objc private func screenParametersChanged() {
        hitZoneWindow.setFrame(hitZoneFrame(), display: false)
        if isPanelVisible {
            panel.setFrame(panelFrame(), display: false)
        }
    }
}
