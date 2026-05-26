# AudioPlaybackCapability

## Overview

AudioPlaybackCapability wraps AVFoundation's `AVPlayer` behind an `AudioPlaybackClient` protocol for HLS audio streaming. Features depend on the Interface protocol — they don't know AVFoundation exists. Unlike other capabilities that wrap 3rd-party SDKs, this wraps a system framework for testability and isolation.

## Architecture

### Module Structure

| Target | Purpose |
|--------|---------|
| `AudioPlaybackCapabilityInterface` | `AudioPlaybackClient` protocol, `AudioPlaybackState` enum, `AudioPlaybackError` enum |
| `AudioPlaybackCapability` | `AVPlayerAudioPlaybackClient` wrapping AVFoundation's AVPlayer |

### Dependencies

```
AudioPlaybackCapabilityInterface → (nothing — zero deps)
AudioPlaybackCapability → AudioPlaybackCapabilityInterface
                        → AVFoundation (system framework, no external package)
```

**Consumed by:**
- App (imports Implementation for wiring `AVPlayerAudioPlaybackClient`)
- MusicFeature (imports Interface only for `AudioPlaybackClient` protocol)

## Interface

### AudioPlaybackClient Protocol

```swift
public protocol AudioPlaybackClient: Sendable {
    func play(url: URL) async
    func pause()
    func resume()
    func stop()
    var stateChanges: AsyncStream<AudioPlaybackState> { get }
}
```

### AudioPlaybackState Enum

```swift
public enum AudioPlaybackState: Sendable, Equatable {
    case idle
    case loading
    case playing
    case paused
    case failed(AudioPlaybackError)
}
```

### AudioPlaybackError Enum

```swift
public enum AudioPlaybackError: Error, Sendable, Equatable {
    case playbackFailed(String)
    case invalidURL
    case networkError(String)
    case unknown(String)
}
```

## Implementation

### AVPlayerAudioPlaybackClient

- Marked `@unchecked Sendable` — AVPlayer is not Sendable but all operations are `@MainActor`
- Uses `@_exported import AudioPlaybackCapabilityInterface`
- Configures `AVAudioSession` with `.playback` category on init (ensures audio plays when silent switch is on)
- KVO on `AVPlayer.timeControlStatus` for play/pause/waiting state detection
- KVO on `AVPlayerItem.status` for error detection
- Uses `AsyncStream.makeStream()` for state emission
- `play(url:)` tears down existing player before creating new one (prevents resource leaks)

### Audio Session Configuration

`AVAudioSession.sharedInstance().setCategory(.playback)` is called in `init()`. This is required even for foreground-only playback — without it, audio is muted when the silent switch is on.

### Background Playback

`UIBackgroundModes: ["audio"]` is set in the root `Project.swift` Info.plist. Combined with the `.playback` audio session category (configured in `AVPlayerAudioPlaybackClient.init()`), this enables audio to continue playing when the app is backgrounded or the device is locked.

### Now Playing Info Center

The `AudioPlaybackCapabilityInterface` defines a `NowPlayingMetadata` struct:

```swift
public struct NowPlayingMetadata: Sendable, Equatable {
    public let title: String
    public let artist: String
    public let artworkURL: URL?
    public let isLiveStream: Bool
}
```

`AVPlayerAudioPlaybackClient` provides two methods for Lock Screen / Control Center metadata:

- **`updateNowPlayingInfo(_:)`** — Populates the stored `nowPlayingInfo` dictionary with title, artist, live stream flag, and `playbackRate: 1.0`. If `artworkURL` is provided, downloads artwork via `URLSession.shared` and sets `MPMediaItemArtwork`. Assigns the dictionary to `MPNowPlayingInfoCenter.default().nowPlayingInfo`.
- **`clearNowPlayingInfo()`** — Resets the stored dictionary and clears `MPNowPlayingInfoCenter`.

**Stored dictionary pattern:** The `nowPlayingInfo` dictionary is kept as a stored property on the client and mutated in-place. This avoids race conditions per Apple guidance and allows the `timeControlStatus` KVO handler to update `playbackRate` (to `1.0` when playing, `0.0` when paused/waiting) without recreating the dictionary. This dynamic rate update is critical — without it, iOS won't show the Now Playing widget.

`MusicEngine` maps its feature-level `NowPlayingInfo` model to `NowPlayingMetadata` (the capability model) after each metadata fetch. Metadata must be set **after** `audioClient.play(url:)` so that `MPNowPlayingInfoCenter` has an active audio session to associate with.

### Remote Commands

`AVPlayerAudioPlaybackClient` registers `MPRemoteCommandCenter` handlers for playback control from Lock Screen, Control Center, AirPods, and car stereos:

- **Enabled**: `playCommand`, `pauseCommand`, `togglePlayPauseCommand` — these call `player.play()` / `player.pause()` directly. State changes flow through the existing `stateChanges` `AsyncStream` via KVO.
- **Disabled**: `nextTrackCommand`, `previousTrackCommand`, `skipForwardCommand`, `skipBackwardCommand` — not applicable for live radio.

Registration is guarded by a `remoteCommandsConfigured` flag to prevent duplicate handler registration across multiple `play(url:)` calls.

### Audio Interruption Handling

Observes `AVAudioSession.interruptionNotification` to handle phone calls, Siri, and other system audio interruptions:

- **`.began`**: The system auto-pauses AVPlayer. KVO on `timeControlStatus` emits `.paused` through `stateChanges` — no manual action needed.
- **`.ended` with `shouldResume`**: Calls `player.play()` to resume playback automatically.

### Route Change Handling

Observes `AVAudioSession.routeChangeNotification` to handle audio route changes:

- **`.oldDeviceUnavailable`** (headphone unplug, Bluetooth disconnect): Calls `player.pause()` to stop audio from unexpectedly playing through the speaker. This is standard iOS behavior expected by users.

## Feature Adoption

When a feature needs audio playback:

1. Add `AudioPlaybackCapabilityInterface` as a dependency in the feature's `Project.swift` (Implementation target)
2. Accept `any AudioPlaybackClient` via the feature factory's init
3. Create `FakeAudioPlaybackClient` in the feature's TestSupport (depends only on Interface)
4. Wire the concrete `AVPlayerAudioPlaybackClient` in `SampleApp.swift` and pass through `ContentView`

### Mini Player Bar

When audio is playing or paused, a `MiniPlayerBar` appears pinned above the tab bar via `.safeAreaInset(edge: .bottom)` on `MusicScreenView`. It shows the current song title, artist, album art thumbnail, and a stop button. Tapping the bar opens the fullscreen player. The bar's visibility is driven by `MusicEngine.shouldShowMiniPlayer` (true for `.playing`/`.paused`, false otherwise).

**Flow:** Play button on hero card → audio streams, mini player bar appears → tapping mini player bar opens fullscreen player.

### Fullscreen Player V2

The fullscreen player (`FullScreenPlayerView`) is presented as a `.fullScreenCover` from `MusicScreenView`, triggered by tapping the mini player bar. It shares the `MusicEngine` instance for playback control while owning a separate `FullScreenPlayerEngine` for favorites and sleep timer state.

**Architecture:**
- `MusicScreenView` owns `MusicEngine` via `@State` and passes it to the mini player bar and fullscreen player
- `FullScreenPlayerView` creates `FullScreenPlayerEngine` as `@State` for favorites/timer concerns
- Child views receive the appropriate engine as `let` — SwiftUI tracks `@Observable` property access automatically

**Views (all in `Implementation/Sources/`):**
- `MiniPlayerBar` — compact bar above tab bar with album art, song info, stop button
- `FullScreenPlayerView` — main container
- `PlayerHeader` — dismiss button, station name, share placeholder
- `PlayerAlbumArtSection` — album art + song title + artist
- `PlayerPlayButton` — gradient-ring play/stop button
- `PlayerToolbar` — pill-shaped footer with Timer, Lyrics (disabled), Favorite, Stations (disabled)
- `FavoriteButton` — heart toggle with floating hearts animation
- `FloatingHeartView` — single animated heart particle via `KeyframeAnimator`
- `SleepTimerSheet` — bottom sheet for timer duration selection

### Favorites

Song favorites are persisted to Firestore via `CloudStorageCapability`, stored in a separate `favorites/{userId}` collection (not embedded in `UserProfile`).

**Data Model:**
- Collection: `favorites`, Document ID: `userId`
- Document structure: `{ "songs": [FavoriteSong] }`
- `FavoriteSong` (Interface): `songTitle`, `artistName`, `albumArtURL: String?`, `favoritedAt: Date`

**Repository:**
- `FavoriteSongRepository` protocol (Interface): `isFavorite`, `addFavorite`, `removeFavorite`
- `CloudFavoriteSongRepository` (Implementation): uses `CloudStorageClient` for Firestore operations
- `FakeFavoriteSongRepository` (TestSupport): in-memory store for previews/tests

**Firestore Security Rule (must be added to Firebase Console):**
```
match /favorites/{userId} {
    allow read, write: if request.auth != null && request.auth.uid == userId;
}
```

**Engine behavior:**
- Optimistic UI: `toggleFavorite()` updates `isFavorite` immediately, persists async, reverts on failure
- Anonymous users: favorite button disabled, tapping shows "Sign in to save favorites"
- Error classification: network errors logged only, unexpected errors reported to `ErrorReporter`

### Sleep Timer

The sleep timer stops playback after a user-selected duration. Managed entirely within `FullScreenPlayerEngine` — no server-side component.

**Durations:** 15 minutes, 30 minutes, 45 minutes, 1 hour (`SleepTimerDuration` enum)

**Behavior:**
- `setSleepTimer(_:)` spawns a `Task` that calls `musicEngine.stop()` after the duration
- `cancelSleepTimer()` cancels the task and clears `activeSleepTimer`
- `tearDown()` is called on `.onDisappear` to clean up when the fullscreen player is dismissed
- Setting a new timer while one is active replaces it (cancels the old one first)

## Streaming & Now Playing

The MusicFeature streams a royalty-free, public HLS radio stream.

**HLS Audio Stream:**
`MusicEngine` holds a single HLS stream URL and hands it directly to `AudioPlaybackClient.play(url:)` — there is no provisioning step. The stream is AAC and works directly with `AVPlayer`.

**Now Playing Metadata:**
Metadata is provided through the `NowPlayingService` protocol. The sample wires `StaticNowPlayingService`, which returns a fixed station descriptor (the public stream carries no per-track API). Because the engine depends on the protocol rather than a concrete service, a live metadata provider could be substituted without changing `MusicEngine`. The engine pushes whatever metadata it receives to `MPNowPlayingInfoCenter` for the lock screen, Control Center, and CarPlay.

## Future Work

- ~~Now-playing metadata via a `NowPlayingService` seam~~ — done (static station descriptor)
- ~~Favorite song persistence to Firestore~~ — implemented via `FavoriteSongRepository` + `CloudFavoriteSongRepository`
- ~~CarPlay~~ — implemented via `CarPlaySceneDelegate` + `CPNowPlayingTemplate`. See `Docs/carplay-engineering.md`.
