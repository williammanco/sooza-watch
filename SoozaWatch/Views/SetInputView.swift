//
//  SetInputView.swift
//  SoozaWatch
//
//  Simple input view for tracking set data: exercise name + current set number
//  Digital Crown for reps/weight adjustment, completion toggle
//

import SwiftUI
import WatchKit

struct SetInputView: View {
    @EnvironmentObject var authManager: AuthManager
    @EnvironmentObject var workoutRepo: WorkoutRepository
    @EnvironmentObject var scheduledRepo: ScheduledWorkoutRepository
    
    let workout: Workout
    let scheduledWorkoutId: String?  // If set, save to scheduled workout progress
    let exerciseId: String
    let setIndex: Int
    let exerciseName: String
    let onComplete: () -> Void
    
    @State private var reps: Int = 0
    @State private var weight: Double = 0
    @State private var isCompleted: Bool = false
    @State private var isSaving: Bool = false
    @State private var inputMode: InputMode = .reps
    @FocusState private var isFocused: Bool
    
    @Environment(\.dismiss) private var dismiss
    
    enum InputMode: String, CaseIterable {
        case reps = "Reps"
        case weight = "Weight"
    }
    
    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                // Header: Exercise name + Set number
                headerView
                
                // Complete button
                completeButton
                
                // Input selector
                inputModeSelector
                
                // Value input with Digital Crown
                valueInputView
                
         
            }
            .padding(.horizontal)
        }
        .navigationTitle("Set \(setIndex + 1)")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            loadSetData()
        }
    }
    
    // MARK: - Views
    
    private var headerView: some View {
        VStack(spacing: 4) {
            Text(exerciseName)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            
            Text("Set \(setIndex + 1)")
                .font(.title3)
                .fontWeight(.semibold)
        }
    }
    
    private var inputModeSelector: some View {
        HStack(spacing: 0) {
            ForEach(InputMode.allCases, id: \.self) { mode in
                Button {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        inputMode = mode
                        WKInterfaceDevice.current().play(.click)
                    }
                } label: {
                    Text(mode.rawValue)
                        .font(.caption2)
                        .fontWeight(inputMode == mode ? .semibold : .regular)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 6)
                        .background(inputMode == mode ? Color.accentColor.opacity(0.3) : Color.clear)
                }
                .buttonStyle(.plain)
            }
        }
        .background(Color.gray.opacity(0.2))
        .clipShape(RoundedRectangle(cornerRadius: 8))
    }
    
    private var valueInputView: some View {
        VStack(spacing: 8) {
            // Main value display - focusable for Digital Crown
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                if inputMode == .reps {
                    Text("\(reps)")
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.accentColor)
                    
                    Text("reps")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                } else {
                    Text(weight.formatted(.number.precision(.fractionLength(1))))
                        .font(.system(size: 48, weight: .bold, design: .rounded))
                        .foregroundStyle(Color.accentColor)
                    
                    Text("kg")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .focusable(true)
            .focused($isFocused)
            .digitalCrownRotation(
                inputMode == .reps ? Binding(
                    get: { Double(reps) },
                    set: { reps = max(0, Int($0)) }
                ) : $weight,
                from: 0,
                through: inputMode == .reps ? 100 : 500,
                by: inputMode == .reps ? 1 : 2.5,
                sensitivity: .medium,
                isContinuous: false,
                isHapticFeedbackEnabled: true
            )
            
            // Quick adjust buttons
            HStack(spacing: 16) {
                quickAdjustButton(increment: inputMode == .reps ? -1 : -2.5)
                quickAdjustButton(increment: inputMode == .reps ? 1 : 2.5)
            }
            
            // Hint
            Text("Turn Crown to adjust")
                .font(.caption2)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 8)
        .onAppear {
            isFocused = true
        }
    }
    
    private func quickAdjustButton(increment: Double) -> some View {
        Button {
            if inputMode == .reps {
                reps = max(0, reps + Int(increment))
            } else {
                weight = max(0, weight + increment)
            }
            WKInterfaceDevice.current().play(.click)
        } label: {
            Image(systemName: increment > 0 ? "plus" : "minus")
                .font(.title3)
                .frame(width: 44, height: 44)
                .background(Color.gray.opacity(0.3))
                .clipShape(Circle())
        }
        .buttonStyle(.plain)
    }
    
    private var completeButton: some View {
        Button {
            saveAndComplete()
        } label: {
            HStack {
                if isSaving {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                } else {
                    Image(systemName: isCompleted ? "checkmark.circle.fill" : "checkmark.circle")
                    Text(isCompleted ? "Update" : "Complete Set")
                }
            }
            .font(.headline)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(isCompleted ? Color.green : Color.accentColor)
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
        .buttonStyle(.plain)
        .disabled(isSaving)
    }
    
    // MARK: - Methods
    
    private func loadSetData() {
        // Load from scheduled workout progress if available
        if let scheduledId = scheduledWorkoutId,
           let scheduled = scheduledRepo.getScheduledWorkout(by: scheduledId),
           let progress = scheduled.exerciseProgress,
           let exercise = progress.first(where: { $0.id == exerciseId }),
           setIndex < exercise.sets.count {
            let set = exercise.sets[setIndex]
            reps = set.reps ?? 0
            weight = set.weight ?? 0
            isCompleted = set.completed
            return
        }
        
        // Fallback to workout template (for non-scheduled workouts or when progress not yet initialized)
        guard let exercise = workout.exercises.first(where: { $0.id == exerciseId }),
              setIndex < exercise.sets.count else {
            return
        }
        
        let set = exercise.sets[setIndex]
        // Use template values for reps/weight but ALWAYS start uncompleted for scheduled workouts
        // (template may have yesterday's completed state)
        reps = set.reps ?? 0
        weight = set.weight ?? 0
        isCompleted = scheduledWorkoutId != nil ? false : set.completed
    }
    
    private func saveAndComplete() {
        isSaving = true
        
        Task {
            do {
                // Save to scheduled workout progress if this is a scheduled workout
                if let scheduledId = scheduledWorkoutId {
                    try await scheduledRepo.updateSet(
                        scheduledWorkoutId: scheduledId,
                        exerciseId: exerciseId,
                        setIndex: setIndex,
                        reps: reps > 0 ? reps : nil,
                        weight: weight > 0 ? weight : nil,
                        duration: nil,
                        completed: true
                    )
                } else {
                    // Fallback: save to workout template (legacy behavior for non-scheduled)
                    guard let exercise = workout.exercises.first(where: { $0.id == exerciseId }),
                          setIndex < exercise.sets.count else {
                        throw SetInputError.exerciseNotFound
                    }
                    
                    let set = exercise.sets[setIndex]
                    var updatedSet = set
                    updatedSet.reps = reps > 0 ? reps : nil
                    updatedSet.weight = weight > 0 ? weight : nil
                    updatedSet.completed = true
                    
                    try await workoutRepo.updateSet(
                        workoutId: workout.id,
                        exerciseId: exerciseId,
                        setId: set.id,
                        updates: updatedSet
                    )
                }
                
                await MainActor.run {
                    isSaving = false
                    isCompleted = true
                    WKInterfaceDevice.current().play(.success)
                    onComplete()
                    dismiss()
                }
            } catch {
                await MainActor.run {
                    isSaving = false
                    WKInterfaceDevice.current().play(.failure)
                    print("[SetInput] Save failed: \(error)")
                }
            }
        }
    }
}

// MARK: - Errors

enum SetInputError: LocalizedError {
    case exerciseNotFound
    
    var errorDescription: String? {
        switch self {
        case .exerciseNotFound:
            return "Exercise not found"
        }
    }
}

#Preview {
    NavigationStack {
        SetInputView(
            workout: Workout(
                name: "Test Workout",
                exercises: [
                    WorkoutExercise(
                        id: "ex1",
                        exerciseId: "exercise1",
                        order: 0,
                        sets: [
                            ExerciseSet(exerciseId: "exercise1", reps: 10, weight: 50, completed: false)
                        ]
                    )
                ]
            ),
            scheduledWorkoutId: nil,
            exerciseId: "ex1",
            setIndex: 0,
            exerciseName: "Bench Press",
            onComplete: {}
        )
        .environmentObject(AuthManager.shared)
        .environmentObject(WorkoutRepository.shared)
        .environmentObject(ScheduledWorkoutRepository.shared)
    }
}
