//
//  WorkoutRepository.swift
//  SoozaWatch
//
//  Repository for fetching and updating workouts from Sooza-web API
//

import Foundation

@MainActor
final class WorkoutRepository: ObservableObject {
    static let shared = WorkoutRepository()
    
    @Published private(set) var workouts: [Workout] = []
    @Published private(set) var exercises: [String: Exercise] = [:] // exerciseId -> Exercise
    @Published private(set) var isLoading = false
    @Published private(set) var error: Error?
    
    private var refreshTask: Task<Void, Never>?
    
    private init() {}
    
    // MARK: - Data Loading
    
    func loadData() async {
        guard !isLoading else { return }
        
        isLoading = true
        error = nil
        
        do {
            // Fetch workouts and exercises in parallel
            async let workoutsTask = APIClient.shared.getWorkouts()
            async let exercisesTask = APIClient.shared.getExercises()
            
            let (fetchedWorkouts, fetchedExercises) = try await (workoutsTask, exercisesTask)
            
            // Update state
            self.workouts = fetchedWorkouts.sorted { $0.updatedAt > $1.updatedAt }
            self.exercises = Dictionary(uniqueKeysWithValues: fetchedExercises.map { ($0.id, $0) })
            
            print("[WorkoutRepo] Loaded \(self.workouts.count) workouts and \(self.exercises.count) exercises")
        } catch let apiError as APIError {
            self.error = apiError
            print("[WorkoutRepo] Failed to load data: \(apiError.localizedDescription)")
            
            // Handle session expiration
            if case .unauthorized = apiError {
                await handleUnauthorized()
            }
        } catch {
            self.error = error
            print("[WorkoutRepo] Failed to load data: \(error.localizedDescription)")
        }
        
        isLoading = false
    }
    
    /// Handle 401 unauthorized - try to refresh session
    private func handleUnauthorized() async {
        print("[WorkoutRepo] Token expired, attempting refresh...")
        let refreshed = await AuthManager.shared.refreshSession()
        if refreshed {
            // Retry loading data with new token
            print("[WorkoutRepo] Session refreshed, retrying load...")
            isLoading = false  // Reset so loadData can run
            await loadData()
        }
    }
    
    func refresh() {
        refreshTask?.cancel()
        refreshTask = Task {
            await loadData()
        }
    }
    
    // MARK: - Fetch Methods
    
    func getWorkout(by id: String) -> Workout? {
        workouts.first { $0.id == id }
    }
    
    func getExerciseName(for exerciseId: String) -> String {
        exercises[exerciseId]?.name ?? "Exercise"
    }
    
    func getExercise(for exerciseId: String) -> Exercise? {
        exercises[exerciseId]
    }
    
    func getActiveWorkouts() -> [Workout] {
        workouts.filter { $0.isActive && !$0.isTemplate }
    }
    
    // MARK: - Update Methods
    
    func updateWorkout(_ workout: Workout) async throws {
        // Build updates dictionary
        var updates: [String: Any] = [
            "exercises": workout.exercises.map { exercise in
                [
                    "id": exercise.id,
                    "exerciseId": exercise.exerciseId,
                    "order": exercise.order,
                    "restBetweenSets": exercise.restBetweenSets,
                    "notes": exercise.notes as Any,
                    "sets": exercise.sets.map { set in
                        var setDict: [String: Any] = [
                            "id": set.id,
                            "exerciseId": set.exerciseId,
                            "completed": set.completed
                        ]
                        if let reps = set.reps { setDict["reps"] = reps }
                        if let weight = set.weight { setDict["weight"] = weight }
                        if let duration = set.duration { setDict["duration"] = duration }
                        if let distance = set.distance { setDict["distance"] = distance }
                        if let incline = set.incline { setDict["incline"] = incline }
                        if let speed = set.speed { setDict["speed"] = speed }
                        return setDict
                    }
                ] as [String: Any]
            }
        ]
        
        if let notes = workout.exercises.first?.notes {
            updates["notes"] = notes
        }
        
        try await APIClient.shared.updateWorkout(workoutId: workout.id, updates: updates)
        
        // Update local state
        if let index = workouts.firstIndex(where: { $0.id == workout.id }) {
            var updatedWorkout = workout
            updatedWorkout.updatedAt = ISO8601DateFormatter().string(from: Date())
            workouts[index] = updatedWorkout
        }
        
        print("[WorkoutRepo] Updated workout: \(workout.id)")
    }
    
    func updateSet(
        workoutId: String,
        exerciseId: String,
        setId: String,
        updates: ExerciseSet
    ) async throws {
        guard var workout = getWorkout(by: workoutId) else {
            throw WorkoutError.notFound
        }
        
        // Find and update the set
        guard let exerciseIndex = workout.exercises.firstIndex(where: { $0.id == exerciseId }),
              let setIndex = workout.exercises[exerciseIndex].sets.firstIndex(where: { $0.id == setId }) else {
            throw WorkoutError.setNotFound
        }
        
        workout.exercises[exerciseIndex].sets[setIndex] = updates
        workout.updatedAt = ISO8601DateFormatter().string(from: Date())
        
        try await updateWorkout(workout)
    }
    
    func markSetCompleted(
        workoutId: String,
        exerciseId: String,
        setId: String,
        completed: Bool
    ) async throws {
        guard var workout = getWorkout(by: workoutId) else {
            throw WorkoutError.notFound
        }
        
        guard let exerciseIndex = workout.exercises.firstIndex(where: { $0.id == exerciseId }),
              let setIndex = workout.exercises[exerciseIndex].sets.firstIndex(where: { $0.id == setId }) else {
            throw WorkoutError.setNotFound
        }
        
        workout.exercises[exerciseIndex].sets[setIndex].completed = completed
        workout.updatedAt = ISO8601DateFormatter().string(from: Date())
        
        // Update local state immediately for responsiveness
        if let workoutIndex = workouts.firstIndex(where: { $0.id == workoutId }) {
            workouts[workoutIndex] = workout
        }
        
        // Sync to server
        try await updateWorkout(workout)
    }
}

// MARK: - Errors

enum WorkoutError: LocalizedError {
    case notFound
    case setNotFound
    case unauthorized
    
    var errorDescription: String? {
        switch self {
        case .notFound:
            return "Workout not found"
        case .setNotFound:
            return "Set not found"
        case .unauthorized:
            return "Not authorized"
        }
    }
}
