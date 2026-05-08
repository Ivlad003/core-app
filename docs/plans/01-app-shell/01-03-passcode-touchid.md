# 01-03 Optional passcode + Touch ID

> **Status:** ⬜ todo
> **Spec:** §4.7 (Login gate), G-P (PBKDF2 fix from predicted-issues)
> **Estimated effort:** 4 hours
> **Depends on:** [01-02 Welcome + signup](01-02-welcome-signup.md), [00-04 Keychain wrapper](../00-foundations/00-04-keychain-wrapper.md)
> **Blocks:** [01-04 Settings shell](01-04-settings-shell.md)

## Why
The optional gate protects Project data from accidental observers. The implementation must be cryptographically correct (PBKDF2, not raw SHA-256 — research G-P fixes).

## Acceptance criteria
- [ ] `AppLockService` — actor with:
  - `enablePasscode(_ pin: String) throws`
  - `enableBiometric() throws` (per `LAContext.canEvaluatePolicy`)
  - `disable() throws`
  - `verify(_ pin: String?) async throws -> Bool` (nil = biometric, non-nil = passcode)
- [ ] Passcode storage:
  - `salt`: 32 bytes from `SecRandomCopyBytes`
  - `hash = PBKDF2-HMAC-SHA256(pin, salt, iterations=600_000, outLen=32)`
  - Stored together in Keychain JSON `{salt, hash, iterations, failedCount, lockoutUntil}`
- [ ] Biometric via `LocalAuthentication.framework`: `LAContext.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics)` with fallback to the macOS user password (`.deviceOwnerAuthentication`).
- [ ] Lockout: 5 consecutive failed attempts → 60-second lockout. Counter in Keychain.
- [ ] Lock screen: native sheet with passcode input field or Face/Touch ID prompt.
- [ ] App lock triggers: at startup (if enabled), on screen-lock event (`NSWorkspace.screensDidLockNotification`), and after a 15-minute inactivity timeout.

## Implementation notes
- `CommonCrypto.CCKeyDerivationPBKDF` for PBKDF2; switch to CryptoKit native PBKDF (macOS 14.0 doesn't have it, requires 15+).
- Biometric returns `LAError.userFallback` → open the passcode UI; `.userCancel` → don't repeat the prompt automatically.
- On machines without Touch ID — hide the biometric option.

## Tests required
- [ ] Unit: PBKDF2 round-trip (salt+pin → same hash).
- [ ] Unit: lockout after 5 failures, reset after success.
- [ ] UI test: enable passcode → relaunch → lock screen → enter pin → unlock.

## Definition of done
- [ ] All AC passed
- [ ] Integration with Settings → Privacy & Security (will be in 01-04)

---

← Previous: [01-02 Welcome + signup](01-02-welcome-signup.md) | ↑ [Index](../README.md) | Next: [01-04 Settings shell →](01-04-settings-shell.md)
