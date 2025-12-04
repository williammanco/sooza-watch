//
//  SoozaWatchApp.swift
//  SoozaWatch
//
//  Created for Sooza Fitness Tracking
//

import SwiftUI

@main
struct SoozaWatchApp: App {
    @StateObject private var authManager = AuthManager.shared
    
    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(authManager)
        }
    }
}
