# 05-01 API-key + Basic + Bearer + Custom auth

> **Status:** ⬜ todo
> **Spec:** §4.3 (supported schemes)
> **Estimated effort:** 4 hours
> **Depends on:** [04-05 Crawler + section picker](../04-llm-extraction/04-05-crawler-sections.md), [00-04 Keychain wrapper](../00-foundations/00-04-keychain-wrapper.md)
> **Blocks:** [05-02 OAuth PKCE](05-02-oauth-pkce.md)

## Why
Most APIs use simple auth schemes. OAuth is a separate story (05-02+); this task covers everything else.

## Acceptance criteria
- [ ] `Credential` model finalized per §8.
- [ ] `CredentialAttacher` actor:
  - `attach(credential: Credential, to request: inout URLRequest) async throws`
  - Supports: API-key (header), API-key (query), Basic, Bearer, Custom headers.
- [ ] **API-key (header)**: adds `headerName: value`.
- [ ] **API-key (query)**: adds `?paramName=value` via `URLComponents.queryItems` (correct URL-encoding).
- [ ] **Basic**: `Authorization: Basic <base64(username:password)>`.
- [ ] **Bearer**: `Authorization: Bearer <token>`.
- [ ] **Custom headers**: array of `(key, value)` pairs.
- [ ] UI form per credential type in `CredentialEditorSheet`:
  - Fields with `SecureField` for secrets.
  - Read-only show `••••<last4>` after save.
  - "Edit / Rotate" button (will be in 05-06).
- [ ] CRUD via `CredentialRepository` actor: `save`, `load`, `delete`. Internally → KeychainService.
- [ ] Per-credential audit fields (§4.3): `created_at`, `last_used_at`, `last_rotated_at`, `last_failed_at`, `last_failure_reason`.

## Implementation notes
- Don't log `credential.value` — use `String.redactSecrets()`.
- Custom headers — the list may include `Authorization` — then it takes priority over auto-attached Bearer.
- On attach failure (Keychain unavailable) — throw a typed error, don't fall back to plaintext.

## Tests required
- [ ] Unit: each type correctly attaches to URLRequest (snapshot test of request hex/headers).
- [ ] Unit: query-key — special chars correctly encoded.
- [ ] Unit: Keychain item is deleted when credential is deleted.

## Definition of done
- [ ] All AC passed
- [ ] CredentialEditorSheet integrated into the Source detail view

---

← Previous: [04-05 Crawler + section picker](../04-llm-extraction/04-05-crawler-sections.md) | ↑ [Index](../README.md) | Next: [05-02 OAuth PKCE →](05-02-oauth-pkce.md)
