# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Build & Development

This is a native iOS app built with Xcode. There are no Makefile or shell scripts — all builds happen through Xcode or `xcodebuild`.

**Build from command line:**
```bash
xcodebuild -project TrackSense.xcodeproj -scheme TrackSense -destination 'platform=iOS Simulator,name=iPhone 16' build
```

**Run tests:**
```bash
xcodebuild test -project TrackSense.xcodeproj -scheme TrackSense -destination 'platform=iOS Simulator,name=iPhone 16'
```

Minimum deployment target is iOS 26. Dependencies are managed via Swift Package Manager inside the Xcode project (no Podfile or Package.swift at repo root).

## Architecture

**MVVM-adjacent with environment-injected managers.** Global state lives in `@ObservableObject` managers passed down as `@EnvironmentObject`. Views own local `@State`; shared app-wide state lives in managers.

### Core Managers (`MusicApp/Managers/`)

| Manager | Responsibility |
|---|---|
| `AuthManager` | Firebase anonymous auth, Apple/Google sign-in, account linking |
| `SongLibraryManager` | Fetches and caches the user's Apple Music library via MusicKit |
| `SessionManager` | Manages the active playback queue; supports drag-and-drop reorder |
| `OverlayManager` | Global success/error overlay messages |
| `QueueSyncManager` | Syncs the queue to Firebase Realtime Database (`session`, `playback`, plus the legacy `queue` path) and handles remote `command`s |

All managers use `@MainActor` and `async/await`. No Combine callbacks — use `Task {}` for async work in views, and cancel tasks in `.onDisappear`.

### Data Flow

- **Local → Cloud (unidirectional):** `SongLibraryManager` aggregates MusicKit library data and writes daily snapshots to Firebase under `YYYY-MM-DD` keys.
- **Queue sync:** `QueueSyncManager` treats the current iPhone as the source of truth; other devices read from Firebase.
- **Playback time** syncs to the cloud every ~1 second.
- MusicKit library requests batch in groups of 25 for genre resolution to avoid rate limits.

### Feature Structure

Features live in `MusicApp/Features/` as self-contained directories, each typically containing a `*View.swift` and `*ViewModel.swift`. Reusable UI goes in `MusicApp/Components/`. Top-level navigation views (HomeView, LibraryView, StatsView, SettingsView, SessionsView, AuthView) live directly in `MusicApp/Views/`.

### Key Patterns

- **Dynamic theming:** `UIImageColors` extracts dominant colors from album artwork; these propagate via view state to tint backgrounds and controls.
- **Navigation:** Uses native SwiftUI `TabView` with a custom Liquid Glass `BottomBar` component.
- **Long titles:** Wrapped in `MarqueeText` for scrolling animation.
- **Image caching:** `ImageDiskCache` handles on-disk artwork caching.
- **Stats models:** `AlbumStat`, `ArtistStat`, `GenreStat` are the primary data structs; `StatFromCloud` represents cloud-sourced stats.

### Backend

Firebase is the sole backend:
- **Auth** — anonymous by default, linkable to Apple/Google
- **Realtime Database** — queue sync, daily listening snapshots
- **Firestore** — additional user data
- **Analytics** — usage tracking
- **Cloud Functions** — `getMusicToken` and `getCredits` require a Firebase ID token; get one with `AuthManager.idToken()` and send it as `Authorization: Bearer`

Firebase config is in `MusicApp/GoogleService-Info.plist`.

## Branches

- `main` — stable releases
- `experimental/queue` — deprecated `TrackSenseQueue` work. Ignore; the active queue implementation is `QueueShadow` in `MusicApp/Features/NowPlaying/NewQueueView.swift`.
