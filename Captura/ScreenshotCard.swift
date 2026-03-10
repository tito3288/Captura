//
//  ScreenshotCard.swift
//  Captura
//
//  Created by Bryan Arambula on 3/9/26.
//

import SwiftUI

struct ScreenshotCard: View {
    let item: ScreenshotItem

    @State private var isHovering = false

    var body: some View {
        VStack(spacing: 4) {
            ZStack(alignment: .topTrailing) {
                Image(nsImage: item.thumbnail)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 120, height: 120)
                    .clipped()
                    .cornerRadius(10)
                    .overlay(
                        RoundedRectangle(cornerRadius: 10)
                            .stroke(Color.white.opacity(isHovering ? 0.4 : 0), lineWidth: 2)
                    )

                if isHovering {
                    Button(action: copyFullImage) {
                        Image(systemName: "doc.on.doc")
                            .font(.system(size: 12))
                            .foregroundStyle(.white)
                            .padding(6)
                            .background(.ultraThinMaterial)
                            .cornerRadius(6)
                    }
                    .buttonStyle(.plain)
                    .padding(4)
                }
            }

            Text(item.url.lastPathComponent)
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(width: 120)
        }
        .frame(width: 120)
        .contentShape(Rectangle())
        .onHover { hovering in
            isHovering = hovering
        }
        .onDrag {
            NSItemProvider(contentsOf: item.url) ?? NSItemProvider()
        }
    }

    private func copyFullImage() {
        guard let image = NSImage(contentsOf: item.url) else { return }
        NSPasteboard.general.clearContents()
        NSPasteboard.general.writeObjects([image])
    }
}
