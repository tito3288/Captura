//
//  ScreenshotItem.swift
//  Captura
//
//  Created by Bryan Arambula on 3/9/26.
//

import AppKit

struct ScreenshotItem: Identifiable {
    let id = UUID()
    let url: URL
    let createdAt: Date
    let thumbnail: NSImage
}
