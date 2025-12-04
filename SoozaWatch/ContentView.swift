//
//  ContentView.swift
//  SoozaWatch
//
//  Root view that handles auth state and navigation
//

import SwiftUI

struct ContentView: View {
    @EnvironmentObject var authManager: AuthManager
    @StateObject private var workoutRepo = WorkoutRepository.shared
    @StateObject private var scheduledRepo = ScheduledWorkoutRepository.shared
    
    var body: some View {
        Group {
            switch authManager.authState {
            case .loading:
                SplashView()
            case .authenticated(_, _):
                TodayWorkoutsView()
                    .environmentObject(workoutRepo)
                    .environmentObject(scheduledRepo)
                    .task {
                        // Load data when authenticated
                        await loadData()
                    }
            case .unauthenticated:
                LoginView()
            case .error(_):
                LoginView()
            }
        }
    }
    
    private func loadData() async {
        await withTaskGroup(of: Void.self) { group in
            group.addTask {
                await workoutRepo.loadData()
            }
            group.addTask {
                await scheduledRepo.loadData()
            }
        }
    }
}

#Preview {
    ContentView()
        .environmentObject(AuthManager.shared)
}
