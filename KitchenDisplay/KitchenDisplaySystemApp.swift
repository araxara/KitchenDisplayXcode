import SwiftUI

// Note: @main is defined in KitchenDisplaySystem.swift
struct KitchenDisplaySystemApp: App {
    var body: some Scene {
        WindowGroup {
            KitchenDisplayView()
        }
        #if os(macOS)
        .defaultSize(width: 1400, height: 900)
        .commands {
            CommandGroup(replacing: .newItem) {}
        }
        #endif
    }
}
