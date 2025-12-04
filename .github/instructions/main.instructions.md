---
applyTo: '**'
---
# SoozaWatch - Apple Watch Fitness App

Standalone watchOS 11 fitness tracking app for the Sooza ecosystem. Uses Sooza-web REST API for data sync - no direct Firebase SDK (not supported on standalone watchOS).

## Architecture Overview

### Tech Stack
- **watchOS 11.0+** minimum deployment target
- **Swift 5.9+** with SwiftUI
- **Xcode 16.0+** required
- **REST API** communication via URLSession to Sooza-web backend

### No Firebase SDK
**CRITICAL**: Firebase SDK does NOT work on standalone watchOS apps. All data sync happens through Sooza-web REST API endpoints at `/api/watch/*`.

### Project Structure
```
SoozaWatch/
├── SoozaWatchApp.swift        # App entry point with @main
├── ContentView.swift          # Root view - auth state routing + data loading
├── Info.plist                 # App configuration
├── Models/
│   └── Workout.swift          # All data models (Workout, Exercise, Set, etc.)
├── Services/
│   ├── AuthManager.swift      # REST API auth with token persistence
│   └── APIClient.swift        # HTTP client for all API endpoints
├── Repositories/
│   ├── WorkoutRepository.swift         # Workout CRUD operations
│   └── ScheduledWorkoutRepository.swift # Scheduled workout operations
├── Views/
│   ├── SplashView.swift       # Loading screen with logo animation
│   ├── LoginView.swift        # Member ID input screen
│   ├── TodayWorkoutsView.swift # Main view - today's scheduled workouts
│   ├── ActiveWorkoutView.swift # Exercise tracking during workout
│   ├── SetInputView.swift     # Reps/weight input with Digital Crown
│   └── RestTimerView.swift    # Countdown timer between sets
└── Assets.xcassets/           # App icons, colors, images
```

## Data Flow Architecture

### Authentication Flow
```
User enters Member ID → APIClient.authenticate() → Sooza-web validates against Firebase
                                                 → Returns token + member info
                                                 → AuthManager saves to UserDefaults
                                                 → ContentView shows TodayWorkoutsView
```

### Token-Based Auth
- **Token format**: Base64 encoded `memberId:timestamp:hmacHash`
- **Expiry**: 24 hours
- **Storage**: UserDefaults (token, memberId, memberName)
- **Header**: `Authorization: Bearer <token>` on all API requests

### Data Loading Pattern
```swift
// ContentView.swift - loads data after successful auth
.task {
    await loadData()
}

private func loadData() async {
    await withTaskGroup(of: Void.self) { group in
        group.addTask { await workoutRepo.loadData() }
        group.addTask { await scheduledRepo.loadData() }
    }
}
```

## Key Patterns

### 1. Singleton Services
All services use shared singleton pattern:
```swift
// Access pattern
AuthManager.shared
APIClient.shared
WorkoutRepository.shared
ScheduledWorkoutRepository.shared
```

### 2. EnvironmentObject for Views
Views receive repositories via SwiftUI environment:
```swift
// In ContentView
TodayWorkoutsView()
    .environmentObject(workoutRepo)
    .environmentObject(scheduledRepo)

// In child views
@EnvironmentObject var workoutRepo: WorkoutRepository
@EnvironmentObject var scheduledRepo: ScheduledWorkoutRepository
```

### 3. MainActor for Repositories
Repositories are `@MainActor` with `@Published` properties:
```swift
@MainActor
final class WorkoutRepository: ObservableObject {
    static let shared = WorkoutRepository()
    
    @Published private(set) var workouts: [Workout] = []
    @Published private(set) var isLoading = false
    @Published private(set) var error: Error?
    
    func loadData() async { ... }
    func refresh() { ... }
}
```

### 4. Async/Await API Calls
All API operations use Swift concurrency:
```swift
func updateSet(workoutId: String, exerciseId: String, setId: String, updates: ExerciseSet) async throws {
    // Update local state
    // Call API
    try await APIClient.shared.updateWorkout(workoutId: workoutId, updates: updates)
}
```

## API Endpoints (Sooza-web)

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/watch/auth` | POST | Authenticate with member ID |
| `/api/watch/workouts` | GET | Fetch user's workouts |
| `/api/watch/workouts` | PUT | Update workout/set data |
| `/api/watch/scheduled` | GET | Fetch scheduled workouts |
| `/api/watch/scheduled` | PUT | Update scheduled workout |
| `/api/watch/scheduled` | POST | Create scheduled workout |
| `/api/watch/exercises` | GET | Fetch exercise definitions |

### API Configuration
```swift
// Services/APIClient.swift
enum APIConfig {
    #if DEBUG
    static let baseURL = "http://localhost:3000/api/watch"  // Dev
    #else
    static let baseURL = "https://sooza.vercel.app/api/watch"  // Prod
    #endif
}
```

## watchOS-Specific Patterns

### 1. No Menu Component
`Menu` is unavailable on watchOS. Use `confirmationDialog` instead:
```swift
// ❌ NOT available on watchOS
Menu { ... } label: { ... }

// ✅ Use confirmationDialog
Button { showingOptions = true } label: { Image(systemName: "ellipsis.circle") }
.confirmationDialog("Options", isPresented: $showingOptions) {
    Button("Finish") { ... }
    Button("Cancel", role: .destructive) { ... }
}
```

### 2. Digital Crown Integration
```swift
.focusable()
.digitalCrownRotation(
    $value,
    from: 0, through: 100, by: 1,
    sensitivity: .medium,
    isContinuous: false,
    isHapticFeedbackEnabled: true
)
```

### 3. Haptic Feedback
```swift
import WatchKit

WKInterfaceDevice.current().play(.click)      // Light tap
WKInterfaceDevice.current().play(.success)    // Success
WKInterfaceDevice.current().play(.failure)    // Error
WKInterfaceDevice.current().play(.notification) // Strong alert
```

### 4. Color.accentColor Usage
Use explicit `Color.accentColor` with `.foregroundStyle()`:
```swift
// ❌ Doesn't work - ShapeStyle doesn't have .accentColor
.foregroundStyle(.accentColor)

// ✅ Works
.foregroundStyle(Color.accentColor)
```

### 5. Navigation with Hashable
Models used with `navigationDestination(item:)` must conform to `Hashable`:
```swift
struct Workout: Identifiable, Codable, Equatable, Hashable { ... }
```

## Model Definitions

### Core Types (Models/Workout.swift)
```swift
// Enums
enum ExerciseType: String, Codable, CaseIterable { case strength, cardio, flexibility, balance }
enum MuscleGroup: String, Codable, CaseIterable { case chest, back, shoulders, ... }
enum WorkoutLocation: String, Codable, CaseIterable { case gym, home, outdoors }

// Data Structures
struct ExerciseSet: Identifiable, Codable, Equatable, Hashable
struct WorkoutExercise: Identifiable, Codable, Equatable, Hashable  
struct Workout: Identifiable, Codable, Equatable, Hashable
struct ScheduledWorkout: Identifiable, Codable, Equatable
struct Exercise: Identifiable, Codable, Equatable
```

## Build & Run

### Prerequisites
1. Xcode 16.0+
2. macOS with watchOS Simulator
3. Sooza-web running on localhost:3000 (for development)

### Build from Terminal
```bash
cd Sooza-iWatch

# Build for simulator
xcodebuild -project SoozaWatch.xcodeproj \
  -scheme SoozaWatch \
  -destination 'platform=watchOS Simulator,name=Apple Watch Series 10 (46mm)' \
  build

# Clean build
xcodebuild -project SoozaWatch.xcodeproj -scheme SoozaWatch clean
```

### Build from Xcode
1. Open `SoozaWatch.xcodeproj`
2. Select Apple Watch simulator target
3. Press ⌘R to build and run

### Configure Development Team
1. Select SoozaWatch target in Xcode
2. Go to Signing & Capabilities
3. Select your Development Team
4. Update Bundle ID if needed (default: `com.sooza.watch`)

## Debugging

### Common Issues

**"Connection Error" on login**
- Verify Sooza-web is running: `cd ../Sooza-web && npm run dev`
- Check `APIConfig.baseURL` matches server
- watchOS simulator may need network access permissions

**"Session expired"**
- Token expired (24hr limit) - login again with Member ID
- Check `AuthManager` token validation

**"Member not found"**
- Member ID doesn't exist in Firebase `members` collection
- Sync member from Sooza mobile app first

**Build errors**
- Clean derived data: `rm -rf ~/Library/Developer/Xcode/DerivedData/SoozaWatch-*`
- Reset package caches in Xcode: File → Packages → Reset Package Caches

### Logs
All components log with prefixes for easy filtering:
- `[Auth]` - Authentication events
- `[WorkoutRepo]` - Workout repository operations
- `[ScheduledRepo]` - Scheduled workout operations
- `[SetInput]` - Set input view operations

View logs in Console.app filtering by "SoozaWatch".

## Key Files Reference

| File | Purpose |
|------|---------|
| `SoozaWatchApp.swift` | App entry point, AuthManager injection |
| `ContentView.swift` | Auth state routing, data loading orchestration |
| `Services/AuthManager.swift` | Login, logout, token management, session persistence |
| `Services/APIClient.swift` | All HTTP requests, response handling, error types |
| `Repositories/WorkoutRepository.swift` | Workout CRUD, exercise name lookup |
| `Repositories/ScheduledWorkoutRepository.swift` | Scheduled workout CRUD, today's workouts |
| `Models/Workout.swift` | All data models and enums |
| `Views/TodayWorkoutsView.swift` | Main view after login |
| `Views/ActiveWorkoutView.swift` | Workout tracking with exercise navigation |
| `Views/SetInputView.swift` | Digital Crown input for reps/weight |

## Related Projects

- **Sooza** (`../Sooza/`) - React Native mobile app
- **Sooza-web** (`../Sooza-web/`) - Next.js admin panel with Watch API endpoints

## API Development

When adding new Watch features, corresponding API endpoints must be added to Sooza-web:

1. Create route in `Sooza-web/app/api/watch/[endpoint]/route.ts`
2. Use `getAdminFirestore()` from `@/lib/firebase/admin`
3. Validate token with `validateWatchToken()` from auth route
4. Add endpoint to `APIClient.swift` in Watch app
5. Update repository with new method
