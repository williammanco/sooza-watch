//
//  APIClient.swift
//  SoozaWatch
//
//  REST API client for Sooza-web backend
//

import Foundation

// MARK: - API Configuration

enum APIConfig {
    // Change this to your actual Sooza-web URL after Vercel deployment
    #if DEBUG
    static let baseURL = "http://localhost:3000/api/watch"
    #else
    // TODO: Replace with your Vercel domain after deployment
    // Example: "https://sooza-web.vercel.app/api/watch"
    static let baseURL = "https://sooza-web.vercel.app/api/watch"
    #endif
    
    static let authEndpoint = "/auth"
    static let workoutsEndpoint = "/workouts"
    static let scheduledEndpoint = "/scheduled"
    static let exercisesEndpoint = "/exercises"
}

// MARK: - API Errors

enum APIError: LocalizedError {
    case invalidURL
    case invalidResponse
    case unauthorized
    case notFound(String)
    case serverError(String)
    case networkError(Error)
    case decodingError(Error)
    
    var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .invalidResponse:
            return "Invalid server response"
        case .unauthorized:
            return "Session expired. Please login again."
        case .notFound(let message):
            return message
        case .serverError(let message):
            return message
        case .networkError(let error):
            return "Network error: \(error.localizedDescription)"
        case .decodingError(let error):
            return "Data error: \(error.localizedDescription)"
        }
    }
}

// MARK: - API Response Types

struct AuthResponse: Codable {
    let success: Bool
    let token: String
    let member: MemberInfo
    
    struct MemberInfo: Codable {
        let id: String
        let name: String
    }
}

struct WorkoutsResponse: Codable {
    let success: Bool
    let workouts: [APIWorkout]
}

struct ScheduledWorkoutsResponse: Codable {
    let success: Bool
    let scheduledWorkouts: [APIScheduledWorkout]
}

struct ExercisesResponse: Codable {
    let success: Bool
    let exercises: [APIExercise]
}

struct GenericResponse: Codable {
    let success: Bool
    let error: String?
}

// MARK: - API Data Models

struct APIWorkout: Codable {
    let id: String
    let name: String
    let description: String?
    let exercises: [APIWorkoutExercise]
    let duration: Int
    let durationWeeks: Int
    let location: String
    let createdAt: String
    let updatedAt: String
    let isTemplate: Bool
    let isActive: Bool
    let tags: [String]?
    let muscleGroups: [String]?
    let scheduledDays: [String]?
    let lastModified: Int?
    
    func toWorkout() -> Workout {
        Workout(
            id: id,
            name: name,
            description: description,
            exercises: exercises.map { $0.toWorkoutExercise() },
            duration: duration,
            durationWeeks: durationWeeks,
            location: WorkoutLocation(rawValue: location) ?? .gym,
            createdAt: createdAt,
            updatedAt: updatedAt,
            isTemplate: isTemplate,
            isActive: isActive,
            tags: tags ?? [],
            muscleGroups: muscleGroups?.compactMap { MuscleGroup(rawValue: $0) },
            scheduledDays: scheduledDays
        )
    }
}

struct APIWorkoutExercise: Codable {
    let id: String
    let exerciseId: String
    let order: Int
    let sets: [APIExerciseSet]
    let restBetweenSets: Int
    let notes: String?
    
    func toWorkoutExercise() -> WorkoutExercise {
        WorkoutExercise(
            id: id,
            exerciseId: exerciseId,
            order: order,
            sets: sets.map { $0.toExerciseSet() },
            restBetweenSets: restBetweenSets,
            notes: notes
        )
    }
}

struct APIExerciseSet: Codable {
    let id: String
    let exerciseId: String
    let reps: Int?
    let weight: Double?
    let duration: Int?
    let distance: Double?
    let incline: Double?
    let speed: Double?
    let completed: Bool
    
    func toExerciseSet() -> ExerciseSet {
        ExerciseSet(
            id: id,
            exerciseId: exerciseId,
            reps: reps,
            weight: weight,
            duration: duration,
            distance: distance,
            incline: incline,
            speed: speed,
            completed: completed
        )
    }
}

struct APIScheduledWorkout: Codable {
    let id: String
    let workoutId: String
    let date: String
    let completed: Bool
    let startTime: String?
    let endTime: String?
    let notes: String?
    let exerciseProgress: [APIWorkoutExercise]?  // Per-schedule set progress
    
    func toScheduledWorkout() -> ScheduledWorkout {
        ScheduledWorkout(
            id: id,
            workoutId: workoutId,
            date: date,
            completed: completed,
            startTime: startTime,
            endTime: endTime,
            notes: notes,
            exerciseProgress: exerciseProgress?.map { $0.toWorkoutExercise() }
        )
    }
}

struct APIExercise: Codable {
    let id: String
    let name: String
    let type: String
    let muscleGroups: [String]
    let targetMuscles: [String]?
    let equipment: [String]
    let description: String?
    let instructions: [String]?
    let imageUrl: String?
    let videoUrl: String?
    
    func toExercise() -> Exercise {
        Exercise(
            id: id,
            name: name,
            type: ExerciseType(rawValue: type) ?? .strength,
            muscleGroups: muscleGroups.compactMap { MuscleGroup(rawValue: $0) },
            targetMuscles: targetMuscles,
            equipment: equipment,
            description: description,
            instructions: instructions,
            imageUrl: imageUrl,
            videoUrl: videoUrl
        )
    }
}

// MARK: - API Client

final class APIClient {
    static let shared = APIClient()
    
    private let session: URLSession
    private let decoder: JSONDecoder
    private let encoder: JSONEncoder
    
    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        session = URLSession(configuration: config)
        
        decoder = JSONDecoder()
        encoder = JSONEncoder()
    }
    
    // MARK: - Authentication
    
    func authenticate(memberId: String) async throws -> AuthResponse {
        let url = URL(string: "\(APIConfig.baseURL)\(APIConfig.authEndpoint)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        
        let body = ["memberId": memberId]
        request.httpBody = try encoder.encode(body)
        
        let (data, response) = try await session.data(for: request)
        try handleResponse(response, data: data)
        
        return try decoder.decode(AuthResponse.self, from: data)
    }
    
    // MARK: - Workouts
    
    func getWorkouts() async throws -> [Workout] {
        let url = URL(string: "\(APIConfig.baseURL)\(APIConfig.workoutsEndpoint)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        try await addAuthHeader(to: &request)
        
        let (data, response) = try await session.data(for: request)
        try handleResponse(response, data: data)
        
        let apiResponse = try decoder.decode(WorkoutsResponse.self, from: data)
        return apiResponse.workouts.map { $0.toWorkout() }
    }
    
    func updateWorkout(workoutId: String, updates: [String: Any]) async throws {
        let url = URL(string: "\(APIConfig.baseURL)\(APIConfig.workoutsEndpoint)")!
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await addAuthHeader(to: &request)
        
        let body: [String: Any] = [
            "workoutId": workoutId,
            "updates": updates
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await session.data(for: request)
        try handleResponse(response, data: data)
    }
    
    // MARK: - Scheduled Workouts
    
    func getScheduledWorkouts() async throws -> [ScheduledWorkout] {
        let url = URL(string: "\(APIConfig.baseURL)\(APIConfig.scheduledEndpoint)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        try await addAuthHeader(to: &request)
        
        let (data, response) = try await session.data(for: request)
        try handleResponse(response, data: data)
        
        let apiResponse = try decoder.decode(ScheduledWorkoutsResponse.self, from: data)
        return apiResponse.scheduledWorkouts.map { $0.toScheduledWorkout() }
    }
    
    func updateScheduledWorkout(scheduledWorkoutId: String, updates: [String: Any]) async throws {
        let url = URL(string: "\(APIConfig.baseURL)\(APIConfig.scheduledEndpoint)")!
        var request = URLRequest(url: url)
        request.httpMethod = "PUT"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await addAuthHeader(to: &request)
        
        let body: [String: Any] = [
            "scheduledWorkoutId": scheduledWorkoutId,
            "updates": updates
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: body)
        
        let (data, response) = try await session.data(for: request)
        try handleResponse(response, data: data)
    }
    
    func createScheduledWorkout(workoutId: String, date: String) async throws -> ScheduledWorkout {
        let url = URL(string: "\(APIConfig.baseURL)\(APIConfig.scheduledEndpoint)")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        try await addAuthHeader(to: &request)
        
        let body = ["workoutId": workoutId, "date": date]
        request.httpBody = try encoder.encode(body)
        
        let (data, response) = try await session.data(for: request)
        try handleResponse(response, data: data)
        
        struct CreateResponse: Codable {
            let success: Bool
            let scheduledWorkout: APIScheduledWorkout
        }
        
        let apiResponse = try decoder.decode(CreateResponse.self, from: data)
        return apiResponse.scheduledWorkout.toScheduledWorkout()
    }
    
    // MARK: - Exercises
    
    func getExercises() async throws -> [Exercise] {
        let url = URL(string: "\(APIConfig.baseURL)\(APIConfig.exercisesEndpoint)")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        try await addAuthHeader(to: &request)
        
        let (data, response) = try await session.data(for: request)
        try handleResponse(response, data: data)
        
        let apiResponse = try decoder.decode(ExercisesResponse.self, from: data)
        return apiResponse.exercises.map { $0.toExercise() }
    }
    
    // MARK: - Helpers
    
    @MainActor private func addAuthHeader(to request: inout URLRequest) throws {
        guard let token = AuthManager.shared.authToken else {
            throw APIError.unauthorized
        }
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
    }
    
    private func handleResponse(_ response: URLResponse, data: Data) throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw APIError.invalidResponse
        }
        
        switch httpResponse.statusCode {
        case 200...299:
            return // Success
        case 401:
            throw APIError.unauthorized
        case 404:
            if let errorResponse = try? decoder.decode(GenericResponse.self, from: data) {
                throw APIError.notFound(errorResponse.error ?? "Not found")
            }
            throw APIError.notFound("Resource not found")
        default:
            if let errorResponse = try? decoder.decode(GenericResponse.self, from: data) {
                throw APIError.serverError(errorResponse.error ?? "Server error")
            }
            throw APIError.serverError("Server error (\(httpResponse.statusCode))")
        }
    }
}
