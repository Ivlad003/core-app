# 00-04 Keychain wrapper

> **Status:** ⬜ todo
> **Spec:** §4.3, §4.7, §5 (Keychain), §4.11.7 (cleanup)
> **Estimated effort:** 3–4 hours
> **Depends on:** [00-03 Privacy logger](00-03-privacy-logger.md)
> **Blocks:** [00-05 CI / lint](00-05-ci-lint.md), [01-03 Passcode + Touch ID](../01-app-shell/01-03-passcode-touchid.md), [02-01 Provider abstraction](../02-ai-providers/02-01-provider-abstraction.md), [05-01 Simple auth](../05-auth/05-01-simple-auth.md)

## Why
All CORE secrets (API keys, OAuth tokens, passcode hash) live in the Keychain. A single centralized wrapper avoids 6 copies of the SecItem API across the codebase.

## Acceptance criteria
- [ ] `KeychainService` — an `actor` with the API:
  - `save(value: Data, account: String, service: String, accessible: KeychainAccessible) throws -> KeychainItemRef`
  - `load(ref: KeychainItemRef) throws -> Data`
  - `update(ref: KeychainItemRef, value: Data) throws`
  - `delete(ref: KeychainItemRef) throws`
  - `deleteAll(matching: KeychainQuery) throws -> Int` — for cascade cleanup (§4.11.7).
- [ ] Defaults: `kSecClassGenericPassword`, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, access group `<TEAM_ID>.com.core.shared`.
- [ ] `KeychainItemRef` — opaque UUID-based wrapper, serializable in SwiftData (`Data` codable).
- [ ] Typed errors: `.duplicateItem`, `.itemNotFound`, `.userInteractionRequired`, `.unhandled(OSStatus)`.
- [ ] `errSecItemNotFound` in `delete` — not an error (idempotent).
- [ ] **Detect cross-device transfer** (§4.10 G-P13): method `verifyAllRefs(refs: [KeychainItemRef]) -> [missing: [KeychainItemRef]]` — used at app start for a banner.

## Implementation notes
- Don't use `KeychainAccess` or other pods — small libraries simplify the API but hide access-group entitlement errors.
- Access group requires the `Keychain Sharing` capability in the `*.entitlements` file. Without it, `SecItemAdd` returns `errSecMissingEntitlement` (-34018) — a typical first-build error (research G-P10 macOS).
- Log all `OSStatus` errors via `Logger.auth` with `.private` privacy.

## Tests required
- [ ] Unit: round-trip save → load → update → delete works.
- [ ] Unit: idempotent delete (deleting the same ref twice).
- [ ] Integration: write, restart the test process, read — value persisted.
- [ ] `verifyAllRefs` returns missing correctly.

## Definition of done
- [ ] All AC passed
- [ ] `*.entitlements` contains `keychain-access-groups`
- [ ] SwiftLint rule `no_direct_secitem` — bans direct `SecItemAdd` outside `KeychainService`

---

← Previous: [00-03 Privacy logger](00-03-privacy-logger.md) | ↑ [Index](../README.md) | Next: [00-05 CI / lint →](00-05-ci-lint.md)
