//
//  AIHackerHouseApp.swift
//  AIHackerHouse
//
//  Created by wind on 2026/5/17.
//

import SwiftUI

@main
struct AIHackerHouseApp: App {
    @StateObject private var appState = AppState()

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .task {
                    appState.start()
                }
        }
    }
}
