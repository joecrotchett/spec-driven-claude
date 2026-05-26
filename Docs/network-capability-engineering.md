# NetworkCapability

## Overview

NetworkCapability wraps Alamofire behind a `NetworkClient` protocol for performing HTTP requests. Features depend on the Interface protocol — they don't know Alamofire exists. This keeps all third-party HTTP library coupling isolated to a single Implementation module.

## Architecture

### Module Structure

| Target | Purpose |
|--------|---------|
| `NetworkCapabilityInterface` | `NetworkClient` protocol, `NetworkRequest` struct, `NetworkResponse` struct, `NetworkError` enum, `HTTPMethod` enum |
| `NetworkCapability` | `AlamofireNetworkClient` wrapping Alamofire |

### Dependencies

```
NetworkCapabilityInterface → (nothing — zero deps)
NetworkCapability → NetworkCapabilityInterface
                  → Alamofire (external, from Alamofire 5.x)
```

**Consumed by:**
- App (imports Implementation for wiring `AlamofireNetworkClient`)
- MusicFeature (imports Interface only for `NetworkClient` protocol — used in `MusicEngine` and `RadioNowPlayingService`)

## Interface

**File:** `Capabilities/NetworkCapability/Interface/Sources/NetworkCapabilityInterface.swift`

### NetworkClient Protocol

```swift
public protocol NetworkClient: Sendable {
    func perform(_ request: NetworkRequest) async throws -> NetworkResponse
}
```

Single `perform()` method. Features construct a `NetworkRequest` and get back a `NetworkResponse` — no Alamofire types leak through.

### NetworkRequest Struct

```swift
public struct NetworkRequest: Sendable {
    public let url: URL
    public let method: HTTPMethod
    public let headers: [String: String]
    public let body: Data?
}
```

Defaults: `method = .get`, `headers = [:]`, `body = nil`.

### NetworkResponse Struct

```swift
public struct NetworkResponse: Sendable {
    public let data: Data
    public let statusCode: Int
    public let headers: [String: String]
}
```

### HTTPMethod Enum

`get`, `post`, `put`, `patch`, `delete` — raw values are uppercase HTTP verbs (e.g., `"GET"`).

### NetworkError Enum

```swift
public enum NetworkError: Error, Sendable {
    case invalidURL
    case requestFailed(statusCode: Int, data: Data?)
    case noData
    case decodingFailed(Error)
    case unknown(Error)
}
```

SDK-agnostic error type. Features catch these and map to user-facing messages in their engine's error mapping layer.

## Implementation

**File:** `Capabilities/NetworkCapability/Implementation/Sources/AlamofireNetworkClient.swift`

- `AlamofireNetworkClient` is a `struct` conforming to `NetworkClient`
- Uses `@_exported import NetworkCapabilityInterface` so consumers of `NetworkCapability` get the Interface types automatically
- Maps `HTTPMethod` raw values to `Alamofire.HTTPMethod`
- Converts `[String: String]` headers to `Alamofire.HTTPHeaders`
- Handles body by constructing a `URLRequest` when body is present, otherwise uses Alamofire's convenience API
- Uses `dataRequest.serializingData().response` (async/await) — no closure-based callbacks
- Maps Alamofire response to `NetworkResponse` or throws `NetworkError`

## Setup

### Package.swift

Alamofire is declared in `Tuist/Package.swift`:
```swift
.package(url: "https://github.com/Alamofire/Alamofire", from: "5.0.0"),
```

Product type is configured as `.framework` in `productTypes`.

## Feature Adoption

When a feature needs HTTP networking:

1. Add `NetworkCapabilityInterface` as a dependency in the feature's `Project.swift` (Implementation target)
2. Accept `any NetworkClient` via the feature factory's init
3. Create `FakeNetworkClient` in the feature's TestSupport (depends only on Interface)
4. Wire the concrete `AlamofireNetworkClient` in `SampleApp.swift` and pass through `ContentView`

### Status

`NetworkCapability` ships as a standalone, self-contained capability — `NetworkClient` (Interface) plus `AlamofireNetworkClient` (Implementation). No feature currently depends on it; it is kept as a reference implementation of the SDK-wrapping pattern and is ready to adopt via the steps above.

## Known Limitations

- **No retry/backoff:** `AlamofireNetworkClient` does not configure Alamofire's `RetryPolicy` or `RequestInterceptor`. Features handle retry logic themselves if needed.
- **No request timeout configuration:** Uses Alamofire's default timeout. A future enhancement could expose timeout as a `NetworkRequest` property.
- **No multipart/upload support:** Only supports simple data requests. File uploads would need an additional protocol method or a separate capability.
