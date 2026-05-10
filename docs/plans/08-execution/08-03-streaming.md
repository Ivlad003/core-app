# 08-03 Streaming SSE / chunked

> **Status:** ✅ done
> **Spec:** §4.6 streaming responses
> **Estimated effort:** 3 hours
> **Depends on:** [08-02 Pipeline](08-02-pipeline.md)
> **Blocks:** [08-04 Binary + errors](08-04-binary-errors.md)

## Why
LLM APIs (OpenAI / Anthropic) and event-streams (GitHub webhooks listen, Stripe events) use SSE. Without streaming the user sees a "general spinner" for 30 seconds.

## Acceptance criteria
- [ ] **SSE detection**: `Content-Type: text/event-stream` → branch into streaming-mode.
- [ ] **Chunked transfer-encoding**: `Transfer-Encoding: chunked` without Content-Type → also stream.
- [ ] `URLSession.bytes(for:)` returns `URLSession.AsyncBytes` — wrap in `AsyncThrowingStream<ExecutionEvent.responseChunk, Error>`.
- [ ] **SSE event parsing**:
  - Multi-line `data: ...` → one event.
  - `event: name` → name.
  - `id: ...` → resume-token (store in `Card.lastEventId`).
  - Empty line → boundary between events.
- [ ] **Card UI render** (integration with §4.5):
  - SSE events render incrementally in the result panel: list of events with timestamp.
  - Auto-scroll to bottom (like a terminal).
  - User can pause auto-scroll with a click.
- [ ] **Backpressure**: if UI render rate < server rate → buffer limited to 1000 events; oldest dropped + warning "Server rate exceeds UI render rate".
- [ ] **Reconnect** (optional, post-MVP): store `lastEventId`, on connection drop — reconnect with `Last-Event-ID` header.

## Implementation notes
- SSE parser — a small state-machine; test with real OpenAI streaming responses.
- `URLSession.AsyncBytes` already works on macOS 14; no polyfill needed.
- Backpressure — `AsyncStream` with `bufferingPolicy: .bufferingNewest(1000)`.

## Tests required
- [ ] Unit: SSE parser correctly assembles multi-line data: events.
- [ ] Unit: backpressure drops oldest, not newest.
- [ ] Integration: live stream to OpenAI streaming API → events sequential.

## Definition of done
- [ ] All AC passed
- [ ] UI renders streaming in real-time

---

← Previous: [08-02 Pipeline](08-02-pipeline.md) | ↑ [Index](../README.md) | Next: [08-04 Binary + errors →](08-04-binary-errors.md)
