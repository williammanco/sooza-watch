//
//  Workout.swift
//  SoozaWatch
//
//  Data models matching document structure from Sooza mobile app
//

import Foundation

// MARK: - Exercise Types

enum ExerciseType: String, Codable, CaseIterable {
    case strength
    case cardio
    case flexibility
    case balance
}

enum MuscleGroup: String, Codable, CaseIterable {
    case chest
    case back
    case shoulders
    case biceps
    case triceps
    case legs
    case core
    case fullBody
}

enum WorkoutLocation: String, Codable, CaseIterable {
    case gym
    case home
    case outdoors
}

// MARK: - Exercise Set

struct ExerciseSet: Identifiable, Codable, Equatable, Hashable {
    let id: String
    let exerciseId: String
    var reps: Int?
    var weight: Double?
    var duration: Int?      // in seconds
    var distance: Double?   // in meters
    var incline: Double?    // percentage
    var speed: Double?      // km/h
    var completed: Bool
    
    init(
        id: String = UUID().uuidString,
        exerciseId: String,
        reps: Int? = nil,
        weight: Double? = nil,
        duration: Int? = nil,
        distance: Double? = nil,
        incline: Double? = nil,
        speed: Double? = nil,
        completed: Bool = false
    ) {
        self.id = id
        self.exerciseId = exerciseId
        self.reps = reps
        self.weight = weight
        self.duration = duration
        self.distance = distance
        self.incline = incline
        self.speed = speed
        self.completed = completed
    }
}

// MARK: - Workout Exercise

struct WorkoutExercise: Identifiable, Codable, Equatable, Hashable {
    let id: String
    let exerciseId: String
    let order: Int
    var sets: [ExerciseSet]
    let restBetweenSets: Int  // in seconds
    var notes: String?
    
    init(
        id: String = UUID().uuidString,
        exerciseId: String,
        order: Int,
        sets: [ExerciseSet] = [],
        restBetweenSets: Int = 60,
        notes: String? = nil
    ) {
        self.id = id
        self.exerciseId = exerciseId
        self.order = order
        self.sets = sets
        self.restBetweenSets = restBetweenSets
        self.notes = notes
    }
    
    var completedSetsCount: Int {
        sets.filter { $0.completed }.count
    }
    
    var totalSetsCount: Int {
        sets.count
    }
    
    var isCompleted: Bool {
        !sets.isEmpty && sets.allSatisfy { $0.completed }
    }
}

// MARK: - Workout

struct Workout: Identifiable, Codable, Equatable, Hashable {
    let id: String
    let name: String
    var description: String?
    var exercises: [WorkoutExercise]
    let duration: Int           // estimated duration in minutes
    let durationWeeks: Int      // number of weeks
    let location: WorkoutLocation
    let createdAt: String
    var updatedAt: String
    let isTemplate: Bool
    var isActive: Bool
    var tags: [String]
    var muscleGroups: [MuscleGroup]?
    var scheduledDays: [String]?
    
    init(
        id: String = UUID().uuidString,
        name: String,
        description: String? = nil,
        exercises: [WorkoutExercise] = [],
        duration: Int = 60,
        durationWeeks: Int = 4,
        location: WorkoutLocation = .gym,
        createdAt: String = ISO8601DateFormatter().string(from: Date()),
        updatedAt: String = ISO8601DateFormatter().string(from: Date()),
        isTemplate: Bool = false,
        isActive: Bool = true,
        tags: [String] = [],
        muscleGroups: [MuscleGroup]? = nil,
        scheduledDays: [String]? = nil
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.exercises = exercises
        self.duration = duration
        self.durationWeeks = durationWeeks
        self.location = location
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isTemplate = isTemplate
        self.isActive = isActive
        self.tags = tags
        self.muscleGroups = muscleGroups
        self.scheduledDays = scheduledDays
    }
    
    var completedExercisesCount: Int {
        exercises.filter { $0.isCompleted }.count
    }
    
    var totalExercisesCount: Int {
        exercises.count
    }
    
    var totalCompletedSets: Int {
        exercises.reduce(0) { $0 + $1.completedSetsCount }
    }
    
    var totalSets: Int {
        exercises.reduce(0) { $0 + $1.totalSetsCount }
    }
    
    var progressPercentage: Double {
        guard totalSets > 0 else { return 0 }
        return Double(totalCompletedSets) / Double(totalSets) * 100
    }
}

// MARK: - Scheduled Workout

struct ScheduledWorkout: Identifiable, Codable, Equatable {
    let id: String
    let workoutId: String
    let date: String            // ISO date string
    var completed: Bool
    var startTime: String?      // ISO date string
    var endTime: String?        // ISO date string
    var notes: String?
    var exerciseProgress: [WorkoutExercise]?  // Per-schedule set progress (separate from workout template)
    
    init(
        id: String = UUID().uuidString,
        workoutId: String,
        date: String,
        completed: Bool = false,
        startTime: String? = nil,
        endTime: String? = nil,
        notes: String? = nil,
        exerciseProgress: [WorkoutExercise]? = nil
    ) {
        self.id = id
        self.workoutId = workoutId
        self.date = date
        self.completed = completed
        self.startTime = startTime
        self.endTime = endTime
        self.notes = notes
        self.exerciseProgress = exerciseProgress
    }
    
    var dateValue: Date? {
        ISO8601DateFormatter().date(from: date) ?? 
        DateFormatter.dateOnly.date(from: date)
    }
    
    var isToday: Bool {
        guard let dateValue else { return false }
        return Calendar.current.isDateInToday(dateValue)
    }
    
    /// Get exercises with progress for this scheduled instance
    /// If no progress exists, returns template exercises with empty/uncompleted sets
    func getExercisesWithProgress(from workout: Workout) -> [WorkoutExercise] {
        if let progress = exerciseProgress, !progress.isEmpty {
            return progress
        }
        // Return fresh exercises with uncompleted sets
        return workout.exercises.map { exercise in
            WorkoutExercise(
                id: exercise.id,
                exerciseId: exercise.exerciseId,
                order: exercise.order,
                sets: exercise.sets.map { set in
                    ExerciseSet(
                        id: set.id,
                        exerciseId: set.exerciseId,
                        reps: set.reps,
                        weight: set.weight,
                        duration: set.duration,
                        distance: set.distance,
                        incline: set.incline,
                        speed: set.speed,
                        completed: false  // Always start uncompleted for new day
                    )
                },
                restBetweenSets: exercise.restBetweenSets,
                notes: exercise.notes
            )
        }
    }
    
    /// Calculate progress for this scheduled instance
    var totalCompletedSets: Int {
        exerciseProgress?.reduce(0) { $0 + $1.completedSetsCount } ?? 0
    }
    
    var totalSets: Int {
        exerciseProgress?.reduce(0) { $0 + $1.totalSetsCount } ?? 0
    }
    
    var progressPercentage: Double {
        guard totalSets > 0 else { return 0 }
        return Double(totalCompletedSets) / Double(totalSets) * 100
    }
}

// MARK: - Exercise (for reference/display)

struct Exercise: Identifiable, Codable, Equatable {
    let id: String
    let name: String
    let type: ExerciseType
    let muscleGroups: [MuscleGroup]
    var targetMuscles: [String]?
    var equipment: [String]
    var description: String?
    var instructions: [String]?
    var imageUrl: String?
    var videoUrl: String?
    var createdAt: String?
    var updatedAt: String?
    var isCustomized: Bool?
    
    init(
        id: String = UUID().uuidString,
        name: String,
        type: ExerciseType = .strength,
        muscleGroups: [MuscleGroup] = [],
        targetMuscles: [String]? = nil,
        equipment: [String] = [],
        description: String? = nil,
        instructions: [String]? = nil,
        imageUrl: String? = nil,
        videoUrl: String? = nil,
        createdAt: String? = nil,
        updatedAt: String? = nil,
        isCustomized: Bool? = nil
    ) {
        self.id = id
        self.name = name
        self.type = type
        self.muscleGroups = muscleGroups
        self.targetMuscles = targetMuscles
        self.equipment = equipment
        self.description = description
        self.instructions = instructions
        self.imageUrl = imageUrl
        self.videoUrl = videoUrl
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.isCustomized = isCustomized
    }
}

// MARK: - Date Formatter Extension

extension DateFormatter {
    static let dateOnly: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter
    }()
    
    static let iso8601Full: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
}
