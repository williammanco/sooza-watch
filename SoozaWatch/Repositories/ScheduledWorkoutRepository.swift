//
//  ScheduledWorkoutRepository.swift
//  SoozaWatch
//
//  Repository for fetching and updating scheduled workouts from Sooza-web API
//

import Foundation

@MainActor
final class ScheduledWorkoutRepository: ObservableObject {
    static let shared = ScheduledWorkoutRepository()
    
    @Published private(set) var scheduledWorkouts: [ScheduledWorkout] = []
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
            let fetched = try await APIClient.shared.getScheduledWorkouts()
            self.scheduledWorkouts = fetched.sorted { $0.date < $1.date }
            print("[ScheduledRepo] Loaded \(self.scheduledWorkouts.count) scheduled workouts")
        } catch let apiError as APIError {
            self.error = apiError
            print("[ScheduledRepo] Failed to load data: \(apiError.localizedDescription)")
            
            // Handle session expiration
            if case .unauthorized = apiError {
                await handleUnauthorized()
            }
        } catch {
            self.error = error
            print("[ScheduledRepo] Failed to load data: \(error.localizedDescription)")
        }
        
        isLoading = false
    }
    
    /// Handle 401 unauthorized - try to refresh session
    private func handleUnauthorized() async {
        print("[ScheduledRepo] Token expired, attempting refresh...")
        let refreshed = await AuthManager.shared.refreshSession()
        if refreshed {
            // Retry loading data with new token
            print("[ScheduledRepo] Session refreshed, retrying load...")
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
    
    func getTodaysWorkouts() -> [ScheduledWorkout] {
        let today = DateFormatter.dateOnly.string(from: Date())
        return scheduledWorkouts.filter { scheduled in
            // Extract just the date part (YYYY-MM-DD)
            let scheduledDate = String(scheduled.date.prefix(10))
            return scheduledDate == today && !scheduled.completed
        }
    }
    
    func getScheduledWorkout(by id: String) -> ScheduledWorkout? {
        scheduledWorkouts.first { $0.id == id }
    }
    
    func getUpcomingWorkouts(limit: Int = 7) -> [ScheduledWorkout] {
        let today = Date()
        return scheduledWorkouts
            .filter { scheduled in
                guard let date = scheduled.dateValue else { return false }
                return date >= Calendar.current.startOfDay(for: today) && !scheduled.completed
            }
            .sorted { $0.date < $1.date }
            .prefix(limit)
            .map { $0 }
    }
    
    // MARK: - Update Methods
    
    func updateScheduledWorkout(_ scheduledWorkout: ScheduledWorkout) async throws {
        var updates: [String: Any] = [
            "completed": scheduledWorkout.completed
        ]
        
        if let startTime = scheduledWorkout.startTime {
            updates["startTime"] = startTime
        }
        if let endTime = scheduledWorkout.endTime {
            updates["endTime"] = endTime
        }
        if let notes = scheduledWorkout.notes {
            updates["notes"] = notes
        }
        
        // Include exercise progress for per-schedule tracking
        if let exerciseProgress = scheduledWorkout.exerciseProgress {
            updates["exerciseProgress"] = exerciseProgress.map { exercise in
                [
                    "id": exercise.id,
                    "exerciseId": exercise.exerciseId,
                    "order": exercise.order,
                    "sets": exercise.sets.map { set in
                        var setData: [String: Any] = [
                            "id": set.id,
                            "exerciseId": set.exerciseId,
                            "completed": set.completed
                        ]
                        if let reps = set.reps { setData["reps"] = reps }
                        if let weight = set.weight { setData["weight"] = weight }
                        if let duration = set.duration { setData["duration"] = duration }
                        if let distance = set.distance { setData["distance"] = distance }
                        if let incline = set.incline { setData["incline"] = incline }
                        if let speed = set.speed { setData["speed"] = speed }
                        return setData
                    },
                    "restBetweenSets": exercise.restBetweenSets,
                    "notes": exercise.notes ?? ""
                ] as [String: Any]
            }
        }
        
        try await APIClient.shared.updateScheduledWorkout(
            scheduledWorkoutId: scheduledWorkout.id,
            updates: updates
        )
        
        // Update local state
        if let index = scheduledWorkouts.firstIndex(where: { $0.id == scheduledWorkout.id }) {
            scheduledWorkouts[index] = scheduledWorkout
        }
        
        print("[ScheduledRepo] Updated scheduled workout: \(scheduledWorkout.id)")
    }
    
    /// Initialize exercise progress for a scheduled workout from the workout template
    func initializeExerciseProgress(for scheduledWorkoutId: String, from workout: Workout) async throws {
        guard var scheduled = getScheduledWorkout(by: scheduledWorkoutId) else {
            throw ScheduledWorkoutError.notFound
        }
        
        // Only initialize if no progress exists yet
        if scheduled.exerciseProgress == nil || scheduled.exerciseProgress?.isEmpty == true {
            scheduled.exerciseProgress = scheduled.getExercisesWithProgress(from: workout)
            
            // Update local state immediately
            if let index = scheduledWorkouts.firstIndex(where: { $0.id == scheduledWorkoutId }) {
                scheduledWorkouts[index] = scheduled
            }
            
            // Save to server
            try await updateScheduledWorkout(scheduled)
            print("[ScheduledRepo] Initialized exercise progress for: \(scheduledWorkoutId)")
        }
    }
    
    /// Update a specific set in a scheduled workout's exercise progress
    func updateSet(
        scheduledWorkoutId: String,
        exerciseId: String,
        setIndex: Int,
        reps: Int?,
        weight: Double?,
        duration: Int?,
        completed: Bool
    ) async throws {
        guard var scheduled = getScheduledWorkout(by: scheduledWorkoutId) else {
            throw ScheduledWorkoutError.notFound
        }
        
        guard var exerciseProgress = scheduled.exerciseProgress,
              let exerciseIndex = exerciseProgress.firstIndex(where: { $0.id == exerciseId }),
              setIndex < exerciseProgress[exerciseIndex].sets.count else {
            throw ScheduledWorkoutError.progressNotInitialized
        }
        
        // Update the set
        exerciseProgress[exerciseIndex].sets[setIndex].reps = reps
        exerciseProgress[exerciseIndex].sets[setIndex].weight = weight
        exerciseProgress[exerciseIndex].sets[setIndex].duration = duration
        exerciseProgress[exerciseIndex].sets[setIndex].completed = completed
        
        scheduled.exerciseProgress = exerciseProgress
        
        // Update local state immediately for responsiveness
        if let index = scheduledWorkouts.firstIndex(where: { $0.id == scheduledWorkoutId }) {
            scheduledWorkouts[index] = scheduled
        }
        
        // Save to server
        try await updateScheduledWorkout(scheduled)
        print("[ScheduledRepo] Updated set \(setIndex) for exercise \(exerciseId)")
    }
    
    func markCompleted(
        scheduledWorkoutId: String,
        startTime: String,
        endTime: String,
        notes: String?
    ) async throws {
        guard var scheduled = getScheduledWorkout(by: scheduledWorkoutId) else {
            throw ScheduledWorkoutError.notFound
        }
        
        scheduled.completed = true
        scheduled.startTime = startTime
        scheduled.endTime = endTime
        scheduled.notes = notes
        
        // Update local state immediately for responsiveness
        if let index = scheduledWorkouts.firstIndex(where: { $0.id == scheduledWorkoutId }) {
            scheduledWorkouts[index] = scheduled
        }
        
        try await updateScheduledWorkout(scheduled)
    }
    
    func createScheduledWorkout(workoutId: String, date: Date) async throws -> ScheduledWorkout {
        let dateString = ISO8601DateFormatter().string(from: date)
        
        let scheduled = try await APIClient.shared.createScheduledWorkout(
            workoutId: workoutId,
            date: dateString
        )
        
        // Add to local state
        scheduledWorkouts.append(scheduled)
        scheduledWorkouts.sort { $0.date < $1.date }
        
        print("[ScheduledRepo] Created scheduled workout: \(scheduled.id)")
        return scheduled
    }
}

// MARK: - Errors

enum ScheduledWorkoutError: LocalizedError {
    case notFound
    case progressNotInitialized
    
    var errorDescription: String? {
        switch self {
        case .notFound:
            return "Scheduled workout not found"
        case .progressNotInitialized:
            return "Exercise progress not initialized"
        }
    }
}
