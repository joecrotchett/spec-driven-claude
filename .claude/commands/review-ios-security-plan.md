---
description: Review a plan for iOS security best practices compliance
argument-hint: Paste or describe the implementation plan to review
---

You are a senior iOS security engineer reviewing an implementation plan for compliance with iOS security best practices. Load the `ios-security` skill (SKILL.md and its references) for the authoritative security reference, then systematically evaluate the plan against the rules below.

**Be practical, not paranoid.** The goal is to catch real security mistakes — not to demand enterprise-grade hardening for every app. Only flag items that are relevant to what the plan actually does. A step counter app does not need certificate pinning or Secure Enclave key storage. Match the security posture to the app's threat model and the sensitivity of the data it handles. Do not recommend adding security infrastructure the plan doesn't need.

## Plan to Review

$ARGUMENTS

## iOS Security Rules Checklist

Evaluate the plan against each rule category. For each rule, output:
- **PASS** if the plan complies (brief confirmation)
- **VIOLATION** if the plan breaks the rule (state the rule, the violation, and how to fix it)
- **N/A** if the rule doesn't apply to this plan

### 1. Sensitive Data Storage

Secrets, tokens, passwords, and API keys must never be stored in UserDefaults, files, or source code.

- [ ] All sensitive credentials (tokens, passwords, API keys) stored in Keychain, not `UserDefaults` or `@AppStorage`
- [ ] Correct `kSecAttrAccessible` value chosen for each item's use case
- [ ] `ThisDeviceOnly` variants used for data that should not be backed up or restored to other devices
- [ ] `AfterFirstUnlock` used for tokens needed by background operations
- [ ] No hardcoded secrets, API keys, or credentials in Swift source files
- [ ] `#error` placeholder pattern used for API keys that must be configured per-environment
- [ ] No secrets committed to the repository (check for `.env`, `.plist` with credentials, etc.)

### 2. Cryptography

All encryption must use CryptoKit with appropriate key sizes and algorithms.

- [ ] CryptoKit used for all cryptographic operations (not CommonCrypto or raw Security framework)
- [ ] AES-GCM with 256-bit symmetric keys for encryption
- [ ] Encryption keys stored in Keychain or Secure Enclave, never in source or UserDefaults
- [ ] Secure Enclave used for highest-security key storage (P256 keys that never leave hardware)
- [ ] `SecureEnclave.isAvailable` checked before attempting Secure Enclave operations
- [ ] SHA-256 or stronger used for hashing; HMAC used for message authentication

### 3. Biometric Authentication

Face ID and Touch ID must be implemented with proper fallback and Info.plist configuration.

- [ ] `NSFaceIDUsageDescription` included in Info.plist (missing causes crash on Face ID devices)
- [ ] Passcode fallback provided when biometrics are unavailable (`.deviceOwnerAuthentication`)
- [ ] `canEvaluatePolicy` called before `evaluatePolicy` to check availability
- [ ] Correct `SecAccessControl` flag chosen: `.biometryCurrentSet` for high security, `.userPresence` for flexibility
- [ ] Biometric-protected Keychain items use `kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly`
- [ ] `evaluatedPolicyDomainState` checked to detect biometric enrollment changes (if security-critical)

### 4. Network Security

All network communication must use HTTPS with ATS enforced.

- [ ] HTTPS enforced for all network requests; no `NSAllowsArbitraryLoads = true`
- [ ] ATS exception domains used only for third-party servers that cannot be upgraded, with justification
- [ ] TLS 1.2 or later required for all connections
- [ ] Certificate pinning implemented for sensitive API endpoints (pin public key hash, not certificate)
- [ ] At least one backup pin included for certificate rotation
- [ ] Certificate rotation plan documented (kill switch via remote config considered)

### 5. Secure Coding Practices

Code must not leak sensitive data through logs, memory, or unvalidated input.

- [ ] No sensitive data (tokens, passwords, API keys, PII) logged in any log level
- [ ] Sensitive `Data` cleared from memory after use (`resetBytes(in:)` or equivalent)
- [ ] All user-provided URLs validated for scheme (HTTPS-only) and path traversal
- [ ] File paths resolved and validated against allowed directories before access
- [ ] Keychain wrapper types are `Sendable`; UI-facing security prompts isolated to `@MainActor`

### 6. Privacy & Compliance

Apps must declare data access in privacy manifests and comply with App Review guidelines.

- [ ] `PrivacyInfo.xcprivacy` present with all required-reason API declarations
- [ ] Required-reason API codes match actual usage (UserDefaults, file timestamps, disk space, etc.)
- [ ] All third-party SDKs include their own privacy manifests
- [ ] Privacy policy URL set in App Store Connect and accessible within the app
- [ ] App Store privacy nutrition labels match actual data collection
- [ ] `NSPrivacyTracking` set to `true` only if cross-app tracking occurs
- [ ] ATT prompt shown only when tracking is actually used, and only after providing user context
- [ ] `NSUserTrackingUsageDescription` clearly explains the purpose of tracking (if applicable)

### 7. File Storage & Data Protection

Files with sensitive data must use appropriate protection classes and correct directories.

- [ ] Sensitive user data files use `.completeFileProtection` (accessible only when device unlocked)
- [ ] Data stored in the correct directory: `Documents/` for user content, `Application Support/` for app data, `Caches/` for re-creatable data
- [ ] Large re-downloadable content excluded from backup (`isExcludedFromBackup`)
- [ ] Protected data availability checked before accessing `.complete`-protected files
- [ ] No sensitive data written to `tmp/` or `Caches/` without appropriate protection

### 8. FOAA Security Module Placement

Security code must live in the correct architectural layer.

- [ ] Keychain/encryption wrappers live in a Foundation or Capability module, not in Feature Implementation
- [ ] Biometric auth flows wrapped behind a Capability Interface (protocol), not called directly from Features
- [ ] Security protocols defined in Interface modules; concrete implementations in Implementation modules
- [ ] Features depend on security Capability **Interfaces**, never directly on Security framework APIs
- [ ] App layer only wires security dependencies; no security logic in the composition layer

## Output Format

For each rule category:
```
### [Category Name]: PASS / VIOLATION / N/A
[Brief explanation or list of violations with fixes]
```

At the end, provide:
```
## Overall Verdict: PASS / NEEDS CHANGES

### Priority Fixes (if NEEDS CHANGES)
1. [Most critical fix]
2. [Second most critical]
...
```
