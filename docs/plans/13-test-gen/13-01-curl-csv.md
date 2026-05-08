# 13-01 Curl test generator + CSV fixtures (deterministic)

> **Status:** ⬜ todo
> **Spec:** §4.14.1, §4.14.2 (curl + CSV), §4.14.2+ (data-driven)
> **Estimated effort:** 4 hours
> **Depends on:** [12-03 Cross-machine fallback UX](../12-persistence/12-03-cross-machine.md)
> **Blocks:** [13-02 Pipeline LLM](13-02-pipeline-llm.md)

## Why
Smoke-tests — most-requested QA feature (VT-3 Yuri). Deterministic templating (no LLM) makes this fast + cost-free.

## Acceptance criteria
- [ ] `CurlGenerator` — pure-Swift function, no actor required (idempotent):
  - `generate(action: Action, defaultValues: [String: Any]) -> String` — bash-compatible `curl` invocation.
- [ ] Output structure:
  ```bash
  #!/usr/bin/env bash
  set -euo pipefail
  : "${CORE_BASE_URL:?missing}"
  : "${CORE_TOKEN:?missing}"  # if Source uses bearer
  
  curl -fsS -X POST "$CORE_BASE_URL/v1/charges" \
    -H "Authorization: Bearer $CORE_TOKEN" \
    -H "Content-Type: application/json" \
    -d '{"amount":1000,"currency":"usd"}'
  ```
- [ ] **Form-driven defaults**: substitutes `Card.defaultValues` into placeholders; secrets — env vars (`$CORE_TOKEN`, `$CORE_API_KEY`).
- [ ] **CSV fixture generator** (§4.14.2+):
  - `generateCsvFixture(action: Action) -> URL` — creates CSV with header (param names) + 1 sample row from defaults.
  - Subfolder `fixtures/<action-id>.csv` in `Project.generatedArtifactsDir`.
- [ ] **CSV runner.sh**:
  - Reads CSV, for each row:
    1. Substitutes placeholders in `tests/<action-id>.curl`.
    2. Runs.
    3. Appends result to `runs/<action-id>-<timestamp>.ndjson` (status, latency, response truncated 1KB).
- [ ] **UI integration**:
  - "Generate CSV fixture…" button in card toolbar → `NSSavePanel`.
  - "Run from CSV…" button in card toolbar → `NSOpenPanel` → preview table with per-row validation → "Run all valid".
  - Progress + Cancel.
- [ ] **Persistence**: artifacts are part of Project state (streamed into `.corebundle` v1.1).

## Implementation notes
- Don't use template engines — Swift string interpolation is simple enough.
- CSV parsing — first try the `swift-csv` SPM package; fallback to a custom parser (RFC 4180-compliant).
- 1KB truncation — don't break on UTF-8 boundaries.

## Tests required
- [ ] Unit: curl generation for GET + POST + multipart.
- [ ] Unit: CSV runner with 5 rows — produces 5 result lines.
- [ ] Snapshot: generated curl for Stripe `POST /charges`.

## Definition of done
- [ ] All AC passed
- [ ] runs/ dir cleanup after 7 days

---

← Previous: [12-03 Cross-machine fallback UX](../12-persistence/12-03-cross-machine.md) | ↑ [Index](../README.md) | Next: [13-02 Pipeline LLM →](13-02-pipeline-llm.md)
