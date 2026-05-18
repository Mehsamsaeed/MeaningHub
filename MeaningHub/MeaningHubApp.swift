//
//  MeaningHubApp.swift
//  MeaningHub
//
//  Created by Mehsam Saeed on 18/05/2026.
//

import SwiftUI

@main
struct MeaningHubApp: App {
    @StateObject private var container = AppContainer.bootstrap()

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environmentObject(container)
                .environmentObject(container.coordinator)
                .environmentObject(container.themeManager)
                .preferredColorScheme(container.themeManager.colorScheme)
        }
    }
}
