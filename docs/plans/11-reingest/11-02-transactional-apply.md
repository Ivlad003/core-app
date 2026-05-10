# 11-02 Transactional apply

> **Status:** ✅ done
> **Spec:** §4.12 (apply)
> **Spec:** §4.12.5 transactionality
> **Estimated effort:** 3 hours
> **Depends on:** [11-01 Pipeline + matching](11-01-pipeline-matching.md)
> **Blocks:** [11-03 Diff UI](11-03-diff-ui.md)

## Why
A diff may have dozens of changes. User clicks Cancel — nothing changed. User clicks Apply — all or nothing.

## Acceptance criteria
- [ ] `ReIngestApplier` actor:
  - `apply(_ result: ReIngestResult, decisions: ApplyDecisions) async throws`
- [ ] `ApplyDecisions` — per-bucket:
  - `addedDecisions: [ActionId: AddDecision]` (.accept | .skip)
  - `removedDecisions: [ActionId: RemoveDecision]` (.markDeprecated | .delete | .keep)
  - `changedDecisions: [ActionId: ChangeDecision]` (.acceptChanges | .keepCurrent)
- [ ] **Atomic transaction**:
  - All changes inside `try modelContext.transaction { ... }`.
  - Exception → rollback, nothing changed.
  - Cancel — a simple no-op (nothing was started).
- [ ] **Cards on removed Actions**:
  - `markDeprecated` — Action → `isDeprecated`; cards remain executable with a warning.
  - `delete` — Action → hard delete; cards transition to orphan (§4.5+).
- [ ] **Schema-changes**: applied atomically; cards may have stale defaults — toast after apply "N cards have updated schemas, check defaults".
- [ ] **Audit**: `reingest_applied` event with the full diff as metadata.

## Implementation notes
- SwiftData `transaction` — one unit. If the change range is large — sub-batches with savepoint?
- On LLM re-extraction — token costs already paid in 11-01; apply is free.
- Don't repeat extract if apply fails — only roll back writes.

## Tests required
- [ ] Unit: apply (mixed bucket) — everything persisted.
- [ ] Unit: simulated exception mid-apply → rollback, store untouched.
- [ ] Integration: re-ingest → diff → cancel → store untouched.

## Definition of done
- [ ] All AC passed
- [ ] Audit reflects all applied changes

---

← Previous: [11-01 Pipeline + matching](11-01-pipeline-matching.md) | ↑ [Index](../README.md) | Next: [11-03 Diff UI →](11-03-diff-ui.md)
