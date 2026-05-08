# 08-01 ExecutionEngine actor + per-Source URLSession

> **Status:** ⬜ todo
> **Spec:** §4.6 architecture (no proxy, native URLSession)
> **Estimated effort:** 3 hours
> **Depends on:** [07-05 Multi-dashboard](../07-cards/07-05-multi-dashboard.md)
> **Blocks:** [08-02 Pipeline](08-02-pipeline.md)

## Why
This is the heart of §4.6. Native execution — no CORS, no proxy. A clear actor boundary separates execution from the UI.

## Acceptance criteria
- [ ] `ExecutionEngine` — `actor`. Singleton, accessible via `@Environment`.
- [ ] `[SourceID: SourceClient]` cache. `SourceClient` — wrapper over `URLSession` per Source.
- [ ] `URLSessionConfiguration` per Source:
  - `timeoutIntervalForRequest = 30` (override per-Source via `Source.timeoutSec`).
  - `timeoutIntervalForResource = 300`.
  - `httpAdditionalHeaders` — static Source-level (User-Agent, custom).
  - `waitsForConnectivity = true`.
  - `requestCachePolicy = .reloadIgnoringLocalCacheData`.
- [ ] API:
  - `execute(card: Card, formValues: [String: Any]) -> AsyncThrowingStream<ExecutionEvent, Error>`
  - Events: `.started(requestId)`, `.progress(bytesSent, bytesReceived)`, `.responseHeaders(headers)`, `.responseChunk(Data)`, `.completed(ExecutionResult)`, `.cancelled`.
- [ ] **Cancel**: `executionTask.cancel()` cleanly closes URLSession task + audit-log entry.
- [ ] **Lifecycle**: on Source delete — `URLSession.invalidateAndCancel()`.

## Implementation notes
- `URLSession.bytes(for:)` for streaming (08-03), `data(for:)` for simple, `download(for:)` for binary (08-04).
- Per-Source rate limit (08-02) — don't confuse with URLSession native max-connections; it's a separate token-bucket.
- Don't use global `URLSession.shared` — it would share connections between Sources, complicating rate-limit and cancel.

## Tests required
- [ ] Unit: SourceClient is created on a per-Source basis.
- [ ] Unit: cancel mid-request → AsyncStream completes with `.cancelled`.
- [ ] Integration: real GET to httpbin.org/anything → response has expected fields.

## Definition of done
- [ ] All AC passed
- [ ] No global state — everything via actor

---

← Previous: [07-05 Multi-dashboard](../07-cards/07-05-multi-dashboard.md) | ↑ [Index](../README.md) | Next: [08-02 Pipeline →](08-02-pipeline.md)
