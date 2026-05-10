# 08-02 Pipeline (assembly + creds + rate-limit + cancel)

> **Status:** ✅ done
> **Spec:** §4.6 pipeline steps 1–8
> **Estimated effort:** 4 hours
> **Depends on:** [08-01 Engine actor](08-01-engine-actor.md)
> **Blocks:** [08-03 Streaming](08-03-streaming.md)

## Why
Pipeline — the conveyor from form values to executed request. Each step (validate, assemble, attach, rate-limit) has a clean responsibility.

## Acceptance criteria
- [ ] Pipeline functions (composable, each returns a `URLRequest` builder):
  1. **Validate**: form values → JSON Schema validator (`required`, `pattern`, `min/max`, `enum`). Error → throw, doesn't crash.
  2. **Assemble URL**: path parameters inline (`/users/{id}` → `/users/123`); query via `URLComponents`.
  3. **Serialize body**: per content-type (`application/json`, `multipart/form-data`, `application/x-www-form-urlencoded`).
  4. **Attach credentials**: `CredentialAttacher` (05-01); for OAuth — `OAuthCoordinator.accessToken()` (05-04).
  5. **Rate-limit**: per-Source token-bucket (10 req/s default, 30 burst). `await` when limit exceeded.
  6. **Execute**: `URLSession.data(for:)` (for non-streaming).
  7. **Measure**: `ContinuousClock` from assembly to last byte.
  8. **Audit**: writes a record to the audit logger (09-01).
- [ ] **Multipart redirect policy** (G-P14 fix):
  - 307/308: re-stream body.
  - 302/303 with POST → GET: warning "Upstream changed method to GET, body not sent".
  - Use `URLSession.uploadTask(with:fromFile:)` for file uploads with progress.
- [ ] **Reactive auth retry** (G-P2):
  - 401 OR 403 with body matching `invalid_token|token_expired|expired_token` → 1 retry after refresh.
- [ ] **Cancellation**: cancel point at each step with checkpoint `try Task.checkpoint()`.

## Implementation notes
- Token-bucket — `actor RateLimiter { var tokens; var lastRefill }`. Not Combine.
- Multipart streaming — write body to a temp file (for redirect) or `InputStream` wrapper.

## Tests required
- [ ] Unit: validate fails → throws.
- [ ] Unit: rate-limit correctly blocks the 11th request.
- [ ] Unit: multipart redirect 307 → body re-streamed.
- [ ] Unit: 401 → refresh → retry — single retry only.

## Definition of done
- [ ] All AC passed
- [ ] Integrated with 05-04 OAuthCoordinator

---

← Previous: [08-01 Engine actor](08-01-engine-actor.md) | ↑ [Index](../README.md) | Next: [08-03 Streaming →](08-03-streaming.md)
