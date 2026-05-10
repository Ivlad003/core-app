# 11-01 Re-ingest pipeline + matching strategy

> **Status:** ✅ done
> **Spec:** §4.12 (re-ingest)
> **Spec:** §4.12 pipeline, §4.12.3 matching
> **Estimated effort:** 4 hours
> **Depends on:** [10-04 Orphan + Trash](../10-lifecycle/10-04-orphan-trash.md)
> **Blocks:** [11-02 Transactional apply](11-02-transactional-apply.md)

## Why
Specs change. Without re-ingest, dashboards rot. Matching strategy — how CORE recognizes that a new Action is the same one, just renamed.

## Acceptance criteria
- [ ] `ReIngestPipeline` actor:
  - `run(source: Source) async throws -> ReIngestResult` — single execution.
  - Re-uses parser / extractor from §03/§04.
- [ ] **Matching strategy** (§4.12.3):
  1. Primary: `operationId` exact match.
  2. Fallback: `(method, path)` exact match.
  3. Rename suggestion: ≥80% Levenshtein similarity → suggest "is this a rename?".
- [ ] `ReIngestResult` fields:
  - `added: [Action]` — new
  - `removed: [Action]` — gone
  - `changed: [(Action, ChangeReason)]` — schema diff
  - `unchanged: [Action]` — identity + schemas match
  - `renameCandidates: [(oldAction, newAction, similarity)]`
- [ ] **Trigger modes**:
  - Manual: "Refresh spec" button in the Source Inspector (`⌘⌥R`).
  - Auto (opt-in): per-Source toggle, every 24 hours (Timer + foreground check).
- [ ] **LLM-extracted sources**: re-extraction — opt-in, with pre-flight cost estimate (integration with §4.13 cache).
- [ ] **Caching**: per-page contentHash (from 04-05) lets unchanged pages be skipped.

## Implementation notes
- Levenshtein implementation — 2D DP, O(n*m); fast for path segments.
- Schema-diff: deep JSON diff; keep `ChangeReason` as structured (not text).
- Don't modify the SwiftData store in this task — only read and return the diff (apply — in 11-02).

## Tests required
- [ ] Unit: matching strategy on synthetic data (rename, delete, add).
- [ ] Unit: similarity ranking is correct.
- [ ] Integration: re-ingest Stripe spec v1 → v2 → diff shows real changes.

## Definition of done
- [ ] All AC passed
- [ ] Auto-trigger 24h opt-in works

---

← Previous: [10-04 Orphan + Trash](../10-lifecycle/10-04-orphan-trash.md) | ↑ [Index](../README.md) | Next: [11-02 Transactional apply →](11-02-transactional-apply.md)
