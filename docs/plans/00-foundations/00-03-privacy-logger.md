# 00-03 Privacy logger (OSLog)

> **Status:** ✅ done
> **Spec:** §7 (OSLog), §4.3 (no secrets in logs), §4.6+ (redact pipeline)
> **Estimated effort:** 3 hours
> **Depends on:** [00-02 SwiftData base](00-02-swiftdata-versioned.md)
> **Blocks:** [00-04 Keychain wrapper](00-04-keychain-wrapper.md)

## Why
Each module will log events (parsing, execution, audit). Without a centralized privacy-aware logger, secrets will leak into Console.app — as happened with Postman (research P5).

## Acceptance criteria
- [ ] `Logging.swift` exports per-subsystem `Logger` instances: `parser`, `extractor`, `auth`, `execution`, `audit`, `ui`.
- [ ] Subsystem: `com.core.app`. Categories: matching the subsystem.
- [ ] **Redact-helper** `String.redactSecrets()` — applies the regex pipeline from §4.2 G-P10:
  - `bearer\s+[A-Za-z0-9._-]{20,}` → `bearer ••••<last4>`
  - `(api[_-]?key|x-api-key)['"\s:=]+([A-Za-z0-9._-]{16,})` → `<key>=••••<last4>`
  - JWT `eyJ[A-Za-z0-9._-]+\.[...]` → `eyJ•••.••.<last4>`
  - PKCS keys `-----BEGIN [A-Z ]+ KEY-----[\s\S]+?-----END...` → `<REDACTED:private-key>`
- [ ] Loggers use `.private` for arguments by default — `logger.info("Auth header: \(value, privacy: .private)")`. The `••••<last4>` mask is for UI prompts only, not the Logger.
- [ ] Custom log-level helper: `logger.audit(...)` writes to both: OSLog + AuditStore (09-01).

## Implementation notes
- Don't use `print()` anywhere in production code; add a SwiftLint rule `no_print` (enabled in 00-05).
- `os.Logger` with `.public` interpolation — for non-sensitive arguments (response status, Source name); `.private` — for everything else.
- Console.app on macOS 15 hides `.private` by default; on debug builds the developer must enable the privacy override (`sudo log config --mode "private_data:on"`) — document this in `docs/dev-guide.md`.

## Tests required
- [ ] Unit: `String.redactSecrets()` masks bearer/api-key/JWT/PEM, doesn't touch ordinary text.
- [ ] Unit: a 50-byte random value with no governing context is NOT masked (false-positive prevention).
- [ ] Snapshot test: a log message with a real token — the token is not present in the output string.

## Definition of done
- [ ] All AC passed
- [ ] Dev doc `docs/dev-guide.md` with usage examples
- [ ] SwiftLint `no_print` enforced

---

← Previous: [00-02 SwiftData base](00-02-swiftdata-versioned.md) | ↑ [Index](../README.md) | Next: [00-04 Keychain wrapper →](00-04-keychain-wrapper.md)
