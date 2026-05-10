# 05-05 Test connection + auto-pick endpoint

> **Status:** ✅ done
> **Spec:** §4.3 "Test connection"
> **Estimated effort:** 3 hours
> **Depends on:** [05-04 Refresh coordinator](05-04-refresh-coordinator.md)
> **Blocks:** [05-06 Rotation + revocation](05-06-rotation-revocation.md)

## Why
Before saving a credential — verify it works. Without this the user wastes time debugging cards when the real cause is a poorly pasted key.

## Acceptance criteria
- [ ] `TestConnectionService` actor:
  - `pickIdempotentEndpoint(source: Source) -> Action?`
  - `test(credential: Credential, source: Source) async throws -> TestResult`
- [ ] **Auto-pick** heuristic:
  1. The first `GET` without required path parameters.
  2. If none — the first `GET` with all parameters optional.
  3. If none — the user picks manually (UI supports).
- [ ] User-overridable: `Source.testActionId` is saved on manual pick.
- [ ] `TestResult`:
  - `.success(latencyMs: Int)` (green ✓)
  - `.authError(httpStatus: Int)` (red — credentials invalid)
  - `.upstreamError(httpStatus: Int)` (yellow — upstream issue, credentials may be valid)
  - `.network(error)` (warning — server unreachable)
- [ ] Timeout: 10 seconds.
- [ ] UI: "Test connection" button in CredentialEditorSheet with spinner + result inline.
- [ ] **In rotation flow (05-06)**: Save button disabled until the test passes ✓ (for security).
  - **Exception**: if upstream `5xx` (not an auth issue) — the user can force-save via the explicit "Save anyway" button.

## Implementation notes
- Reuse the ExecutionEngine pipeline (08-02) for the test request — same attach-credentials path.
- Don't log the request body of the test request.

## Tests required
- [ ] Unit: pickIdempotentEndpoint filters correctly.
- [ ] Unit: TestResult mapping for 200/401/500/timeout.
- [ ] UI test: Test connection button → spinner → result.

## Definition of done
- [ ] All AC passed
- [ ] "Save anyway" path provided for the 5xx case

---

← Previous: [05-04 Refresh coordinator](05-04-refresh-coordinator.md) | ↑ [Index](../README.md) | Next: [05-06 Rotation + revocation →](05-06-rotation-revocation.md)
