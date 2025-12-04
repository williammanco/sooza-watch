//
//  ActiveWorkoutView.swift
//  SoozaWatch
//
//  View for actively tracking a workout, showing current exercise and navigation
//

import SwiftUI

struct ActiveWorkoutView: View {
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var workoutRepo: WorkoutRepository
    @EnvironmentObject var scheduledRepo: ScheduledWorkoutRepository
    
    let workout: Workout
    let scheduledWorkoutId: String?
    
    @State private var currentExerciseIndex: Int = 0
    @State private var showingRestTimer = false
    @State private var workoutStartTime: Date?
    @State private var showingCompletion = false
    @State private var showingOptions = false
    @State private var isInitialized = false
    
    @Environment(\.dismiss) private var dismiss
    
    // Get exercises from scheduled workout progress (per-day tracking) or workout template
    private var exercises: [WorkoutExercise] {
        if let scheduledId = scheduledWorkoutId,
           let scheduled = scheduledRepo.getScheduledWorkout(by: scheduledId),
           let progress = scheduled.exerciseProgress, !progress.isEmpty {
            return progress
        }
        // Fallback to workout template (for non-scheduled workouts)
        return workout.exercises
    }
    
    // Check if exercise progress has been initialized for this scheduled workout
    private var hasExerciseProgress: Bool {
        guard let scheduledId = scheduledWorkoutId,
              let scheduled = scheduledRepo.getScheduledWorkout(by: scheduledId) else {
            return false
        }
        return scheduled.exerciseProgress != nil && !scheduled.exerciseProgress!.isEmpty
    }
    
    var body: some View {
        Group {
            if !isInitialized {
                initializingView
            } else if let exercise = currentExercise {
                exerciseView(exercise)
            } else {
                emptyExerciseView
            }
        }
        .navigationTitle(workout.name)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingOptions = true
                } label: {
                    Image(systemName: "ellipsis.circle")
                }
            }
        }
        .confirmationDialog("Workout Options", isPresented: $showingOptions) {
            Button("Finish Workout") {
                finishWorkout()
            }
            Button("Cancel Workout", role: .destructive) {
                dismiss()
            }
            Button("Continue", role: .cancel) { }
        }
        .sheet(isPresented: $showingRestTimer) {
            RestTimerView(
                duration: currentExercise?.restBetweenSets ?? 60,
                onComplete: {
                    showingRestTimer = false
                }
            )
        }
        .alert("Workout Complete!", isPresented: $showingCompletion) {
            Button("Done") {
                dismiss()
            }
        } message: {
            Text("Great job! You've completed all exercises.")
        }
        .task {
            await initializeWorkout()
        }
    }
    
    // MARK: - Initialization
    
    private func initializeWorkout() async {
        if workoutStartTime == nil {
            workoutStartTime = Date()
        }
        
        // Initialize exercise progress for this scheduled workout if needed
        if let scheduledId = scheduledWorkoutId {
            do {
                try await scheduledRepo.initializeExerciseProgress(for: scheduledId, from: workout)
            } catch {
                print("[ActiveWorkout] Failed to initialize progress: \(error)")
            }
        }
        
        isInitialized = true
    }
    
    // MARK: - Computed Properties
    
    private var currentExercise: WorkoutExercise? {
        guard currentExerciseIndex < exercises.count else { return nil }
        return exercises[currentExerciseIndex]
    }
    
    private var exerciseName: String {
        guard let exercise = currentExercise else { return "Exercise" }
        return workoutRepo.getExerciseName(for: exercise.exerciseId)
    }
    
    private var totalExercises: Int {
        exercises.count
    }
    
    private var isFirstExercise: Bool {
        currentExerciseIndex == 0
    }
    
    private var isLastExercise: Bool {
        currentExerciseIndex >= totalExercises - 1
    }
    
    private var totalCompletedSets: Int {
        exercises.reduce(0) { $0 + $1.completedSetsCount }
    }
    
    private var totalSets: Int {
        exercises.reduce(0) { $0 + $1.totalSetsCount }
    }
    
    // MARK: - Views
    
    private var initializingView: some View {
        VStack(spacing: 12) {
            ProgressView()
                .progressViewStyle(.circular)
            Text("Preparing workout...")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
    
    private func exerciseView(_ exercise: WorkoutExercise) -> some View {
        ScrollView {
            VStack(spacing: 12) {
                // Progress indicator
                progressHeader
                
                // Exercise name
                Text(exerciseName)
                    .font(.headline)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                
                // Sets list
                setsListView(exercise)
                
                // Navigation buttons
                navigationButtons
            }
            .padding(.horizontal)
        }
    }
    
    private var progressHeader: some View {
        HStack {
            Text("\(currentExerciseIndex + 1)/\(totalExercises)")
                .font(.caption)
                .foregroundStyle(.secondary)
            
            Spacer()
            
            // Overall progress (from scheduled workout progress)
            Text("\(totalCompletedSets)/\(totalSets) sets")
                .font(.caption)
                .foregroundStyle(Color.accentColor)
        }
    }
    
    private func setsListView(_ exercise: WorkoutExercise) -> some View {
        VStack(spacing: 8) {
            ForEach(Array(exercise.sets.enumerated()), id: \.element.id) { index, set in
                // For scheduled workouts without progress yet, show as uncompleted
                let displaySet = scheduledWorkoutId != nil && !hasExerciseProgress
                    ? ExerciseSet(
                        id: set.id,
                        exerciseId: set.exerciseId,
                        reps: set.reps,
                        weight: set.weight,
                        duration: set.duration,
                        completed: false
                    )
                    : set
                
                NavigationLink {
                    SetInputView(
                        workout: workout,
                        scheduledWorkoutId: scheduledWorkoutId,
                        exerciseId: exercise.id,
                        setIndex: index,
                        exerciseName: exerciseName,
                        onComplete: {
                            // Show rest timer after completing a set
                            if !set.completed {
                                showingRestTimer = true
                            }
                        }
                    )
                    .environmentObject(workoutRepo)
                    .environmentObject(scheduledRepo)
                } label: {
                    SetRowView(
                        setNumber: index + 1,
                        set: displaySet
                    )
                }
                .buttonStyle(.plain)
            }
        }
    }
    
    private var navigationButtons: some View {
        HStack(spacing: 12) {
            // Previous button
            Button {
                withAnimation {
                    currentExerciseIndex = max(0, currentExerciseIndex - 1)
                }
            } label: {
                Image(systemName: "chevron.left")
                    .frame(width: 44, height: 44)
                    .background(Color.gray.opacity(0.3))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(isFirstExercise)
            .opacity(isFirstExercise ? 0.3 : 1)
            
            Spacer()
            
            // Rest timer button
            Button {
                showingRestTimer = true
            } label: {
                Image(systemName: "timer")
                    .frame(width: 44, height: 44)
                    .background(Color.orange.opacity(0.3))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
            
            Spacer()
            
            // Next button
            Button {
                withAnimation {
                    if isLastExercise {
                        // Check if all sets are completed
                        if totalCompletedSets == totalSets {
                            finishWorkout()
                        } else {
                            // Show completion anyway
                            showingCompletion = true
                        }
                    } else {
                        currentExerciseIndex = min(totalExercises - 1, currentExerciseIndex + 1)
                    }
                }
            } label: {
                Image(systemName: isLastExercise ? "checkmark" : "chevron.right")
                    .frame(width: 44, height: 44)
                    .background(isLastExercise ? Color.green.opacity(0.3) : Color.gray.opacity(0.3))
                    .clipShape(Circle())
            }
            .buttonStyle(.plain)
        }
        .padding(.top, 8)
    }
    
    private var emptyExerciseView: some View {
        VStack(spacing: 16) {
            Image(systemName: "figure.strengthtraining.traditional")
                .font(.system(size: 40))
                .foregroundStyle(.secondary)
            
            Text("No exercises")
                .font(.headline)
            
            Text("Add exercises in the Sooza app")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }
    
    // MARK: - Methods
    
    private func finishWorkout() {
        guard let startTime = workoutStartTime,
              let scheduledId = scheduledWorkoutId else {
            dismiss()
            return
        }
        
        Task {
            do {
                try await scheduledRepo.markCompleted(
                    scheduledWorkoutId: scheduledId,
                    startTime: ISO8601DateFormatter().string(from: startTime),
                    endTime: ISO8601DateFormatter().string(from: Date()),
                    notes: nil
                )
            } catch {
                print("[ActiveWorkout] Failed to mark completed: \(error)")
            }
            
            await MainActor.run {
                showingCompletion = true
            }
        }
    }
}

// MARK: - Set Row View

struct SetRowView: View {
    let setNumber: Int
    let set: ExerciseSet
    
    var body: some View {
        HStack {
            // Set number
            Text("Set \(setNumber)")
                .font(.caption)
                .foregroundStyle(set.completed ? .secondary : .primary)
            
            Spacer()
            
            // Values
            HStack(spacing: 8) {
                if let reps = set.reps {
                    Text("\(reps) reps")
                        .font(.caption2)
                }
                
                if let weight = set.weight {
                    Text("\(Int(weight)) kg")
                        .font(.caption2)
                }
                
                if let duration = set.duration {
                    Text("\(duration)s")
                        .font(.caption2)
                }
            }
            .foregroundStyle(.secondary)
            
            // Completion indicator
            Image(systemName: set.completed ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(set.completed ? .green : .secondary)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(set.completed ? Color.green.opacity(0.1) : Color.gray.opacity(0.15))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
}

#Preview {
    NavigationStack {
        ActiveWorkoutView(
            workout: Workout(
                name: "Full Body Workout",
                exercises: [
                    WorkoutExercise(
                        exerciseId: "ex1",
                        order: 0,
                        sets: [
                            ExerciseSet(exerciseId: "ex1", reps: 10, weight: 50, completed: true),
                            ExerciseSet(exerciseId: "ex1", reps: 10, weight: 50, completed: false),
                            ExerciseSet(exerciseId: "ex1", reps: 10, weight: 50, completed: false)
                        ]
                    ),
                    WorkoutExercise(
                        exerciseId: "ex2",
                        order: 1,
                        sets: [
                            ExerciseSet(exerciseId: "ex2", reps: 12, weight: 30, completed: false)
                        ]
                    )
                ]
            ),
            scheduledWorkoutId: nil
        )
        .environmentObject(AuthManager.shared)
        .environmentObject(WorkoutRepository.shared)
        .environmentObject(ScheduledWorkoutRepository.shared)
    }
}
