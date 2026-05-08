# 05-06 Credential rotation + OAuth revocation

> **Status:** ⬜ todo
> **Spec:** §4.3 Rotation flow + OAuth revocation
> **Estimated effort:** 3 hours
> **Depends on:** [05-05 Test connection](05-05-test-connection.md)
> **Blocks:** [06-01 Action picker](../06-action-selection/06-01-action-picker.md)

## Why
Keys get rotated, OAuth sessions get revoked. CORE must close the loop "created → used → rotate → deleted" with upstream cleanup.

## Acceptance criteria
- [ ] **Rotation flow**:
  - In `CredentialEditorSheet` the value field is read-only by default, showing `••••<last4>`.
  - "Rotate" button unlocks editing.
  - Save button disabled until the test (05-05) passes.
  - After save: `SecItemUpdate` (not Add — to avoid duplicates), `last_rotated_at = now`.
  - Audit log entry: `credential_rotated`.
- [ ] **OAuth upstream revocation**:
  - `RevocationService` actor: `revoke(credential: Credential) async`
  - If `Source.revocationEndpoint` is present (RFC 7009) — POST with `token` + `token_type_hint=refresh_token`, then access_token.
  - 2xx / 404 / 410 — success.
  - 5xx / network error → audit log `revocation_failed`, proceed with local cleanup.
  - 3-second UI timeout; non-blocking toast on failure.
- [ ] **Revocation triggers**:
  - `Source → Disconnect` (keep Actions/Cards, drop creds).
  - `Source → Delete` (cascade).
  - `Credential → Revoke` (manual).
  - On OAuth rotation — the old refresh token is revoked (best-effort).
- [ ] **Discovery**: `revocation_endpoint` for OpenAPI Sources — from `securitySchemes.oauth2.flows.*.revocationUrl` (OpenAPI 3.1) or from the discovery document `/.well-known/oauth-authorization-server`.
- [ ] Manual entry for LLM-extracted Sources: "Revocation URL" field in Source settings.

## Implementation notes
- Don't block the UI during revocation; run it in the background.
- Local Keychain entry deletion — after the revocation attempt regardless of result (otherwise the user gets stuck with an orphan secret).
- Don't retry revocation on 5xx — single attempt.

## Tests required
- [ ] Unit: rotation flow — Save active after ✓ test.
- [ ] Unit: revocation 200/404/500 — local cleanup always succeeds.
- [ ] Unit: discovery URL parse works for GitHub, Google, Auth0 sample docs.

## Definition of done
- [ ] All AC passed
- [ ] Disconnect and Delete in the sidebar trigger revocation

---

← Previous: [05-05 Test connection](05-05-test-connection.md) | ↑ [Index](../README.md) | Next: [06-01 Action picker →](../06-action-selection/06-01-action-picker.md)
