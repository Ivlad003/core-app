# 05-04 Refresh-mutex + rotation atomicity + wake handler

> **Status:** ⬜ todo
> **Spec:** §4.3 OAuth refresh strategy, G-P1/G-P2/G-P8/G-P9
> **Estimated effort:** 4 hours
> **Depends on:** [05-03 Universal Links](05-03-universal-links.md)
> **Blocks:** [05-05 Test connection](05-05-test-connection.md)

## Why
Race conditions and rotation errors are the top issues in Insomnia/Bruno/n8n (research). CORE must close that gap in a coordinator actor.

## Acceptance criteria
- [ ] `OAuthCoordinator` — actor per Source-Credential:
  - `accessToken() async throws -> String` — returns a valid access token, serializes refresh.
  - `forceRefresh() async throws` — for reactive triggers from 08-02.
- [ ] **Per-Source mutex (G-P1)**: all refresh operations for a single credential are serialized. Concurrent callers `await` the same task via `AsyncStream` broadcast.
- [ ] **Proactive refresh** (§4.3): before each `accessToken()` — if `expires_at - now ≤ 30s`, trigger refresh.
- [ ] **Reactive (G-P2)**: trigger refresh on upstream `401` OR `403 + body matching invalid_token|token_expired|expired_token`. Only 1 retry; second 401/403 → `auth_required`.
- [ ] **Rotation atomicity (G-P8)**: if response contains a new `refresh_token`:
  1. Write the new one to Keychain via `SecItemUpdate` (atomic).
  2. Only after the successful write — use the new one for subsequent requests.
  3. The old refresh is NEVER deleted before confirming the write of the new one.
- [ ] **Wake-from-sleep (G-P9)**: subscribe to `NSWorkspace.didWakeNotification`. On wake — for all OAuth Sources check `expires_at`; if `<5 min` — proactive refresh in a background Task.
- [ ] **Refresh-token expiry**: `invalid_grant` from IdP → `Source.authStatus = .expired`, banner in card UI "Re-authenticate".

## Implementation notes
- One coordinator instance per (source-id, credential-id). `CoordinatorRegistry` (singleton actor) holds them.
- `AsyncStream` for broadcast — every caller receives `for await token in stream`.
- NEVER perform parallel refresh for one credential.

## Tests required
- [ ] Unit: 5 parallel `accessToken()` calls → 1 refresh executes, 5 receive the same token.
- [ ] Unit: 401 → reactive refresh → retry → success.
- [ ] Unit: rotation — new refresh_token replaces the old one only after successful write.
- [ ] Manual: sleep Mac for 30 min → wake → first request doesn't trigger 401.

## Definition of done
- [ ] All AC passed
- [ ] Integration with the 08-02 ExecutionEngine pipeline

---

← Previous: [05-03 Universal Links](05-03-universal-links.md) | ↑ [Index](../README.md) | Next: [05-05 Test connection →](05-05-test-connection.md)
