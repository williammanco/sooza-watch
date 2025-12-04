# SoozaWatch

Standalone Apple Watch fitness tracking app for the Sooza ecosystem. Track your workouts in real-time during gym sessions without requiring your iPhone.

## Requirements

- watchOS 11.0+ (Apple Watch SE 1st gen or later)
- Xcode 16.0+
- Swift 5.9+

## Features

- **Today's Workouts**: View scheduled workouts for the current day
- **Active Workout Tracking**: Navigate through exercises during your workout
- **Set Input**: Track reps and weight for each set using Digital Crown
- **Rest Timer**: Configurable countdown timer with haptic feedback
- **API Sync**: Real-time sync with Sooza mobile app via Sooza-web REST API
- **Offline Support**: Local data persistence with UserDefaults

## Architecture

```
SoozaWatch/
├── SoozaWatchApp.swift        # App entry point
├── ContentView.swift          # Root view with auth state handling
├── Models/
│   └── Workout.swift          # Core data models (Workout, Exercise, Set)
├── Services/
│   ├── AuthManager.swift      # REST API authentication with token persistence
│   └── APIClient.swift        # HTTP client for Sooza-web API
├── Repositories/
│   ├── WorkoutRepository.swift         # Workout CRUD operations
│   └── ScheduledWorkoutRepository.swift # Scheduled workout operations
├── Views/
│   ├── SplashView.swift       # Loading screen with Sooza logo
│   ├── LoginView.swift        # Member ID login screen
│   ├── TodayWorkoutsView.swift # Main view - today's scheduled workouts
│   ├── ActiveWorkoutView.swift # Exercise navigation during workout
│   ├── SetInputView.swift     # Reps/weight input with Digital Crown
│   └── RestTimerView.swift    # Countdown rest timer
└── Assets.xcassets/           # App icons and colors
```

## Setup

### 1. Open in Xcode

```bash
cd Sooza-iWatch
open SoozaWatch.xcodeproj
```

### 2. Configure API Endpoint

Edit `Services/APIClient.swift` to set your Sooza-web API URL:

```swift
enum APIConfig {
    #if DEBUG
    static let baseURL = "http://localhost:3000/api/watch"  // Local development
    #else
    static let baseURL = "https://sooza.vercel.app.com/api/watch"  // Production
    #endif
}
```

### 3. Start Sooza-web Server

The Watch app requires the Sooza-web backend to be running:

```bash
cd ../Sooza-web
npm run dev
```

### 4. Set Development Team

1. Select `SoozaWatch` target
2. Go to Signing & Capabilities
3. Select your Development Team

### 5. Run

1. Select Apple Watch simulator or connected device
2. Build and run (⌘R)

## Usage Flow

1. **Launch**: App shows splash screen with Sooza logo while checking auth
2. **Login**: Enter your Member ID (find it in Sooza mobile app under Settings → Profile)
3. **Today View**: See scheduled workouts for today, or start any active workout
4. **Start Workout**: Tap a workout card to begin
5. **Track Sets**: 
   - Navigate between exercises using chevron buttons
   - Tap a set row to open input view
   - Use Digital Crown to adjust reps/weight
   - Tap "Complete Set" to save and trigger rest timer
6. **Rest Timer**: Automatic countdown between sets with haptic alerts
7. **Finish**: Complete all sets or tap menu → "Finish Workout"

## API Architecture

The app communicates with Sooza-web backend via REST API:

| Endpoint | Method | Description |
|----------|--------|-------------|
| `/api/watch/auth` | POST | Authenticate with member ID |
| `/api/watch/workouts` | GET | Fetch user's workouts |
| `/api/watch/workouts` | PUT | Update workout/set data |
| `/api/watch/scheduled` | GET | Fetch scheduled workouts |
| `/api/watch/scheduled` | PUT | Update scheduled workout |
| `/api/watch/scheduled` | POST | Create scheduled workout |
| `/api/watch/exercises` | GET | Fetch exercise definitions |

### Authentication

- Uses token-based authentication (Bearer token in Authorization header)
- Token generated via HMAC-SHA256 with 24-hour expiry
- Token and member info persisted in UserDefaults for session restoration

### Data Flow

1. **Login**: User enters Member ID → API validates against Firestore `members` collection → Returns token
2. **Load Data**: App fetches workouts, exercises, and scheduled workouts on successful auth
3. **Track Workout**: Set completions and updates synced to server in real-time
4. **Session Restore**: On app launch, token/member info restored from UserDefaults

## Backend Requirements

The Sooza-web backend must have these API routes implemented:

- `app/api/watch/auth/route.ts` - POST authentication
- `app/api/watch/workouts/route.ts` - GET/PUT workouts
- `app/api/watch/scheduled/route.ts` - GET/PUT/POST scheduled workouts
- `app/api/watch/exercises/route.ts` - GET exercises

See `Sooza-web/app/api/watch/` for implementation.

## Debugging

### Common Issues

**"Connection Error"**
- Verify Sooza-web is running on `localhost:3000`
- Check network connectivity between Watch simulator and dev machine

**"Session expired"**
- Token has expired (24hr expiry) - re-login with Member ID

**"Member not found"**
- Verify Member ID exists in Sooza mobile app
- Check Firebase `members` collection has the user

### Logs

- Watch app logs prefixed with `[Auth]`, `[WorkoutRepo]`, `[ScheduledRepo]`
- Use Console.app to view watchOS simulator logs

## Future Enhancements

- [ ] Watch Connectivity for iPhone pairing
- [ ] Workout complications for Apple Watch face
- [ ] Health app integration (workout duration, calories)
- [ ] Offline queue for operations when disconnected
- [ ] Background refresh for scheduled workouts

## Related Projects

- [Sooza](../Sooza/) - React Native mobile app
- [Sooza-web](../Sooza-web/) - Next.js admin panel with Watch API
