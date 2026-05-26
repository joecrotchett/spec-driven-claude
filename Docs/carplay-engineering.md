# CarPlay Integration

## Overview

CarPlay integration enables live radio playback and controls on the car's infotainment screen. The implementation is an App-layer scene delegate — not a separate Capability module — because CarPlay is a system framework for scene lifecycle, not a 3rd-party SDK that features consume.

The key insight: `CPNowPlayingTemplate.shared` reads directly from `MPNowPlayingInfoCenter` and `MPRemoteCommandCenter`, both of which are already configured by `AVPlayerAudioPlaybackClient`. CarPlay support required no changes to the audio infrastructure.

## Architecture

```
┌─────────────────────┐    ┌────────────────────────────┐
│   iPhone Scene       │    │   CarPlay Scene             │
│   (SwiftUI views)    │    │   (CPNowPlayingTemplate)    │
│                      │    │                             │
│   MusicView          │    │   Song title, artist,       │
│   FullScreenPlayer   │    │   album art, play/pause     │
└──────────┬───────────┘    └──────────┬─────────────────┘
           │                           │
           └──── shared instance ──────┘
           AVPlayerAudioPlaybackClient
           MPNowPlayingInfoCenter
           MPRemoteCommandCenter
```

Both scenes share the same app process and the same `AVPlayerAudioPlaybackClient` instance. Play/pause from the car screen flows through `MPRemoteCommandCenter` (already registered). Metadata displayed on the car screen comes from `MPNowPlayingInfoCenter` (already populated by `updateNowPlayingInfo`).

### Key Files

| File | Purpose |
|------|---------|
| `App/Sources/CarPlaySceneDelegate.swift` | `CPTemplateApplicationSceneDelegate` — connects CarPlay interface, sets root template |
| `Project.swift` | Entitlement (`com.apple.developer.carplay-audio`) + scene manifest in Info.plist |

## Scene Manifest

The CarPlay scene is declared in `Project.swift`'s Info.plist configuration under `UIApplicationSceneManifest`:

```swift
"UIApplicationSceneManifest": [
    "UIApplicationSupportsMultipleScenes": true,
    "UISceneConfigurations": [
        "CPTemplateApplicationSceneSessionRoleApplication": [
            ["UISceneConfigurationName": "CarPlay",
             "UISceneDelegateClassName": "$(PRODUCT_MODULE_NAME).CarPlaySceneDelegate"]
        ]
    ]
]
```

iOS creates the CarPlay scene automatically when the phone connects to a CarPlay-compatible car. The SwiftUI window scene (phone UI) continues to use the implicit `@main App` lifecycle.

## Template Structure

`CPNowPlayingTemplate.shared` is set as the root template. For a single-station live radio app, this is the correct and simplest approach. The template automatically displays:

- **Song title** — from `MPMediaItemPropertyTitle`
- **Artist** — from `MPMediaItemPropertyArtist`
- **Album artwork** — from `MPMediaItemPropertyArtwork`
- **LIVE indicator** — from `MPNowPlayingInfoPropertyIsLiveStream`
- **Play/pause controls** — from `MPRemoteCommandCenter` play/pause/togglePlayPause handlers

No `CPTabBarTemplate` or `CPListTemplate` is needed — there's one station and one stream.

## Entitlement

CarPlay requires the `com.apple.developer.carplay-audio` entitlement. This is configured in `Project.swift`:

```swift
entitlements: .dictionary([
    "com.apple.developer.carplay-audio": .boolean(true),
])
```

**To obtain the entitlement:**
1. Go to [developer.apple.com/carplay](https://developer.apple.com/carplay)
2. Submit your app details for the "Audio" category
3. Apple reviews and approves (can take days to weeks)
4. Create a new provisioning profile containing the entitlement

Without this entitlement, the app won't appear in the CarPlay Simulator or on a real CarPlay unit. The code compiles and builds without it — it just won't activate at runtime.

## Testing

- **Unit tests:** Not applicable. `CarPlaySceneDelegate` is App-layer composition code using system types that cannot be faked. The underlying audio infrastructure is already tested via `MusicEngine` and `FakeAudioPlaybackClient` unit tests.
- **CarPlay Simulator:** Requires the entitlement in the provisioning profile. Enable via Xcode menu: I/O > External Displays > CarPlay.
- **Physical CarPlay:** Connect to a CarPlay-compatible car or aftermarket head unit.

## Future Work

- **`CPTabBarTemplate`** with "Now Playing" + "Favorites" tabs for browsable content
- **`CPListTemplate`** for displaying favorite songs list
- **Station selection** if multiple stations are added in the future
- **CarPlay-specific artwork caching** to reduce network requests on slow car connections
