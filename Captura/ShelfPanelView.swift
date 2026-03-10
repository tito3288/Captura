//
//  ShelfPanelView.swift
//  Captura
//
//  Created by Bryan Arambula on 3/9/26.
//

import SwiftUI

struct VisualEffectBackground: NSViewRepresentable {
    let material: NSVisualEffectView.Material
    let blendingMode: NSVisualEffectView.BlendingMode

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = .active
        view.isEmphasized = true
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
    }
}

struct ShelfPanelView: View {
    @ObservedObject var screenshotWatcher: ScreenshotWatcher

    var body: some View {
        HStack(spacing: 12) {
            ForEach(0..<3, id: \.self) { index in
                if index < screenshotWatcher.latestScreenshots.count {
                    ScreenshotCard(item: screenshotWatcher.latestScreenshots[index])
                } else {
                    placeholderCard
                }
            }
        }
        .padding(16)
        .background(
            VisualEffectBackground(material: .hudWindow, blendingMode: .behindWindow)
                .clipShape(RoundedRectangle(cornerRadius: 16))
        )
    }

    private var placeholderCard: some View {
        VStack(spacing: 4) {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.white.opacity(0.08))
                .frame(width: 120, height: 120)
                .overlay(
                    Image(systemName: "camera")
                        .font(.system(size: 24))
                        .foregroundStyle(.white.opacity(0.2))
                )

            Text(" ")
                .font(.system(size: 11))
                .frame(width: 120)
        }
        .frame(width: 120)
    }
}
