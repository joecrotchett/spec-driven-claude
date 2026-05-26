# CloudStorageCapability

## Overview

CloudStorageCapability wraps Firebase Firestore behind a generic `CloudStorageClient` protocol for document-based CRUD operations. Features depend on the Interface protocol — they don't know Firestore exists. The protocol uses `Codable` types and string-based collection/document paths, making it SDK-agnostic.

## Architecture

### Module Structure

| Target | Purpose |
|--------|---------|
| `CloudStorageCapabilityInterface` | `CloudStorageClient` protocol, `CloudStorageError` enum |
| `CloudStorageCapability` | `FirebaseCloudStorageClient` wrapping Firebase Firestore |

### Dependencies

```
CloudStorageCapabilityInterface → (nothing — zero deps)
CloudStorageCapability → CloudStorageCapabilityInterface
                       → FirebaseFirestore (external, from firebase-ios-sdk)
```

**Consumed by:**
- App (imports Implementation for wiring `FirebaseCloudStorageClient`)
- AuthenticationFeature (imports Interface for `CloudStorageClient`, used by `CloudUserProfileRepository`)
- MusicFeature (imports Interface for `CloudStorageClient`, used by `CloudFavoriteSongRepository`)

## Interface

### CloudStorageClient Protocol

```swift
public protocol CloudStorageClient: Sendable {
    func getDocument<T: Codable & Sendable>(collection: String, documentId: String, type: T.Type) async throws -> T?
    func setDocument(_ value: some Codable & Sendable, collection: String, documentId: String) async throws
    func mergeDocument(_ value: some Codable & Sendable, collection: String, documentId: String) async throws
    func deleteDocument(collection: String, documentId: String) async throws
}
```

- `getDocument` returns `nil` if the document doesn't exist (no error)
- `setDocument` creates or fully overwrites a document
- `mergeDocument` updates fields without overwriting the entire document
- All methods use `Codable` for serialization via Firestore's native encoder/decoder

### CloudStorageError

Domain error enum: `documentNotFound`, `permissionDenied`, `encodingFailed`, `decodingFailed`, `networkError`, `quotaExceeded`, `unavailable`, `unknown`. Pure error types — no `LocalizedError` conformance. Features using CloudStorage map errors to user messages in their own Implementation.

## Implementation

`FirebaseCloudStorageClient` uses `Firestore.firestore()` and maps Firestore operations:
- `getDocument` → `snapshot.data(as: T.self)` (Firestore Codable support)
- `setDocument` → `setData(from: value)`
- `mergeDocument` → `setData(from: value, merge: true)`
- Error mapping: `FirestoreErrorCode.Code` → `CloudStorageError`

## Firestore Security Rules

User profile documents use owner-only access:

```
match /users/{userId} {
    allow read, write: if request.auth != null && request.auth.uid == userId;
}
match /favorites/{userId} {
    allow read, write: if request.auth != null && request.auth.uid == userId;
}
```

## Known Limitations

- **No real-time listeners:** Only request/response operations. `addSnapshotListener` support would require extending the protocol.
- **No queries:** Only single-document operations by ID. Collection queries (where, orderBy, limit) would need additional protocol methods.
- **No batch writes:** Each operation is a single document transaction.
- **No offline persistence configuration:** Uses Firestore's default offline behavior.
