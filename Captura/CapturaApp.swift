//
//  CapturaApp.swift
//  Captura
//
//  Created by Bryan Arambula on 3/9/26.
//

import SwiftUI

@main
struct CapturaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}
