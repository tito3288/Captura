//
//  AppDelegate.swift
//  Captura
//
//  Created by Bryan Arambula on 3/9/26.
//

import AppKit
import ServiceManagement
import UserNotifications

class AppDelegate: NSObject, NSApplicationDelegate {
    private var statusItem: NSStatusItem!
    private var launchAtLoginItem: NSMenuItem!
    private var screenshotWatcher: ScreenshotWatcher!
    private var hotCornerWindow: HotCornerWindow!

    func applicationDidFinishLaunching(_ notification: Notification) {
        setupStatusItem()
        screenshotWatcher = ScreenshotWatcher()
        screenshotWatcher.startWatching()

        hotCornerWindow = HotCornerWindow(screenshotWatcher: screenshotWatcher)
    }

    private func setupStatusItem() {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)

        if let button = statusItem.button {
            button.image = NSImage(systemSymbolName: "camera.viewfinder", accessibilityDescription: "Captura")
        }

        let menu = NSMenu()

        // — Title (disabled, non-clickable)
        let titleItem = NSMenuItem(title: "Captura", action: nil, keyEquivalent: "")
        titleItem.isEnabled = false
        menu.addItem(titleItem)

        // — Launch at Login toggle
        launchAtLoginItem = NSMenuItem(
            title: "Launch at Login",
            action: #selector(toggleLaunchAtLogin),
            keyEquivalent: ""
        )
        launchAtLoginItem.target = self
        launchAtLoginItem.state = SMAppService.mainApp.status == .enabled ? .on : .off
        menu.addItem(launchAtLoginItem)

        menu.addItem(NSMenuItem.separator())

        // — Open Screenshots Folder
        let openFolderItem = NSMenuItem(
            title: "Open Screenshots Folder",
            action: #selector(openScreenshotsFolder),
            keyEquivalent: ""
        )
        openFolderItem.target = self
        menu.addItem(openFolderItem)

        menu.addItem(NSMenuItem.separator())

        // — Quit
        menu.addItem(NSMenuItem(title: "Quit Captura", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        statusItem.menu = menu
    }

    @objc private func openScreenshotsFolder() {
        NSWorkspace.shared.open(screenshotWatcher.resolvedScreenshotFolder())
    }

    private func showLaunchAtLoginTipIfNeeded() {
        guard !UserDefaults.standard.bool(forKey: "hasShownLaunchAtLoginTip") else { return }

        let center = UNUserNotificationCenter.current()
        center.requestAuthorization(options: [.alert]) { granted, _ in
            guard granted else { return }

            let content = UNMutableNotificationContent()
            content.title = "Captura is ready"
            content.body = "Hover the bottom-right corner of your screen to see your 3 most recent screenshots instantly."

            let request = UNNotificationRequest(identifier: "launchAtLoginTip", content: content, trigger: nil)
            center.add(request)
        }

        UserDefaults.standard.set(true, forKey: "hasShownLaunchAtLoginTip")
    }

    @objc private func toggleLaunchAtLogin() {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
                launchAtLoginItem.state = .off
            } else {
                try SMAppService.mainApp.register()
                launchAtLoginItem.state = .on
                showLaunchAtLoginTipIfNeeded()
            }
        } catch {
            print("Launch at Login error: \(error)")
        }
    }
}
