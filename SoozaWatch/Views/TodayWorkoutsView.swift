//
//  TodayWorkoutsView.swift
//  SoozaWatch
//
//  Main view showing today's scheduled workouts
//

import SwiftUI

struct TodayWorkoutsView: View {
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var workoutRepo: WorkoutRepository
    @EnvironmentObject var scheduledRepo: ScheduledWorkoutRepository
    
    @State private var selectedWorkout: Workout?
    @State private var selectedScheduledId: String?
    
    var body: some View {
        NavigationStack {
            Group {
                if workoutRepo.isLoading || scheduledRepo.isLoading {
                    loadingView
                } else if todaysWorkouts.isEmpty {
                    emptyStateView
                } else {
                    workoutListView
                }
            }
            .navigationTitle("Today")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button(action: refresh) {
                        Image(systemName: "arrow.clockwise")
                    }
                }
            }
            .navigationDestination(item: $selectedWorkout) { workout in
                ActiveWorkoutView(
                    workout: workout,
                    scheduledWorkoutId: selectedScheduledId
                )
                .environmentObject(workoutRepo)
                .environmentObject(scheduledRepo)
            }
        }
    }
    
    // MARK: - Computed Properties
    
    private var todaysWorkouts: [(scheduled: ScheduledWorkout, workout: Workout)] {
        scheduledRepo.getTodaysWorkouts().compactMap { scheduled in
            guard let workout = workoutRepo.getWorkout(by: scheduled.workoutId) else {
                return nil
            }
            return (scheduled, workout)
        }
    }
    
    private var activeWorkouts: [Workout] {
        workoutRepo.getActiveWorkouts()
    }
    
    // MARK: - Views
    
    private var loadingView: some View {
        VStack(spacing: 12) {
            ProgressView()
                .progressViewStyle(.circular)
            Text("Loading...")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
    
    private var emptyStateView: some View {
        VStack(spacing: 16) {
            Image(systemName: "calendar.badge.checkmark")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            
            Text("No Workouts Today")
                .font(.headline)
            
            if !activeWorkouts.isEmpty {
                Text("Start an active workout")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                ScrollView {
                    LazyVStack(spacing: 8) {
                        ForEach(activeWorkouts) { workout in
                            QuickStartButton(workout: workout) {
                                selectedScheduledId = nil
                                selectedWorkout = workout
                            }
                        }
                    }
                }
            } else {
                Text("Schedule workouts in the Sooza app")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .padding()
    }
    
    private var workoutListView: some View {
        ScrollView {
            LazyVStack(spacing: 12) {
                ForEach(todaysWorkouts, id: \.scheduled.id) { item in
                    WorkoutCard(
                        workout: item.workout,
                        scheduled: item.scheduled,
                        exerciseNameProvider: { workoutRepo.getExerciseName(for: $0) }
                    ) {
                        selectedScheduledId = item.scheduled.id
                        selectedWorkout = item.workout
                    }
                }
                
                // Quick access to other active workouts
                if !activeWorkouts.filter({ workout in
                    !todaysWorkouts.contains { $0.workout.id == workout.id }
                }).isEmpty {
                    Divider()
                        .padding(.vertical, 8)
                    
                    Text("Other Workouts")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    
                    ForEach(activeWorkouts.filter { workout in
                        !todaysWorkouts.contains { $0.workout.id == workout.id }
                    }) { workout in
                        QuickStartButton(workout: workout) {
                            selectedScheduledId = nil
                            selectedWorkout = workout
                        }
                    }
                }
            }
            .padding(.horizontal)
        }
    }
    
    // MARK: - Methods
    
    private func refresh() {
        workoutRepo.refresh()
        scheduledRepo.refresh()
    }
}

// MARK: - Workout Card

struct WorkoutCard: View {
    let workout: Workout
    let scheduled: ScheduledWorkout
    let exerciseNameProvider: (String) -> String
    let onTap: () -> Void
    
    // Calculate progress from scheduled workout's exerciseProgress, not workout template
    private var totalSets: Int {
        if let progress = scheduled.exerciseProgress {
            return progress.reduce(0) { $0 + $1.sets.count }
        }
        // Default to workout template if no progress yet
        return workout.exercises.reduce(0) { $0 + $1.sets.count }
    }
    
    private var completedSets: Int {
        scheduled.exerciseProgress?.reduce(0) { $0 + $1.completedSetsCount } ?? 0
    }
    
    private var progressPercentage: Double {
        guard totalSets > 0 else { return 0 }
        return Double(completedSets) / Double(totalSets) * 100
    }
    
    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 8) {
                // Header
                HStack {
                    Text(workout.name)
                        .font(.headline)
                        .lineLimit(1)
                    
                    Spacer()
                    
                    Image(systemName: "chevron.right")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                
                // Info row
                HStack(spacing: 12) {
                    Label("\(workout.exercises.count)", systemImage: "figure.strengthtraining.traditional")
                    Label("\(workout.duration)m", systemImage: "clock")
                }
                .font(.caption2)
                .foregroundStyle(.secondary)
                
                // Progress bar (shows today's progress, not template progress)
                if totalSets > 0 {
                    VStack(alignment: .leading, spacing: 4) {
                        ProgressView(value: progressPercentage, total: 100)
                            .tint(.accentColor)
                        
                        Text("\(completedSets)/\(totalSets) sets")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding()
            .background(Color.gray.opacity(0.2))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Quick Start Button

struct QuickStartButton: View {
    let workout: Workout
    let onTap: () -> Void
    
    var body: some View {
        Button(action: onTap) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(workout.name)
                        .font(.caption)
                        .lineLimit(1)
                    
                    Text("\(workout.exercises.count) exercises")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                
                Spacer()
                
                Image(systemName: "play.fill")
                    .font(.caption)
                    .foregroundStyle(Color.accentColor)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color.gray.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 8))
        }
        .buttonStyle(.plain)
    }
}

#Preview {
    TodayWorkoutsView()
        .environmentObject(AuthManager.shared)
        .environmentObject(WorkoutRepository.shared)
        .environmentObject(ScheduledWorkoutRepository.shared)
}
