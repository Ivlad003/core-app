# 99-08 Action chaining (DAG model) (v2.0)

> **Status:** ⬜ todo (v2.0)
> **Spec:** §9 v2.0, research G-P18 (Retool/n8n hidden coupling pain)
> **Estimated effort:** 12+ hours
> **Depends on:** [99-07 Cross-platform](99-07-cross-platform.md)
> **Blocks:** — (final task)

## Why
Chaining — a powerful feature, but Retool/n8n history shows: implemented poorly = years of bugs. CORE must do this as an **explicit DAG**, not implicit `onSuccess` coupling.

## Acceptance criteria
- [ ] **Pre-implementation: RFC document** `docs/rfc-chaining.md`:
  - Data model: explicit DAG.
  - Edge cases: cycle detection, items vs single, parallel branches, error propagation.
  - UX: visual flow editor.
  - Migration story for existing v1.x dashboards.
  - **Don't proceed without partner review.**
- [ ] **Data model**:
  - `Card.dependsOn: [CardId]` — explicit deps.
  - `Card.outputBinding: [{varName: String, expression: jq}]` — extract to vars.
  - `Card.inputBinding: [{paramName: String, source: VarOrInput}]` — bind from upstream vars.
- [ ] **Save-time validation**:
  - Cycle detection (DAG check via DFS).
  - Var-name conflict detection.
  - Type compatibility (jq output → form-field type).
- [ ] **Items vs single**: explicit `Card.executionMode = .single | .forEachItem(arrayBinding)` — for list-iteration.
- [ ] **Visual flow editor**:
  - Tab "Flow" alongside the Dashboard tab.
  - Canvas with cards as nodes, edges as deps.
  - Drag-create edges, click edge to edit binding.
- [ ] **Execution**:
  - Topological sort → execute in order.
  - Parallel branches execute concurrently (cards without shared deps).
  - On error: configurable strategy (.failFast | .continueOnError).
- [ ] **Audit log**: chain execution as one logical unit + per-card sub-entries.

## Implementation notes
- Don't start implementation until the RFC is approved.
- If the feature undermines MVP simplicity — cut it and leave the "open chained-tab in browser" fallback.
- Lessons from research: Retool's `onSuccess` callbacks don't show deps — the user can't visually see "what's connected to what". CORE must SHOW IT.

## Tests required
- [ ] Unit: cycle detection.
- [ ] Unit: topological sort.
- [ ] Integration: 5-step chain (login → create → read → update → delete) executes correctly.

## Definition of done
- [ ] All AC passed
- [ ] RFC reviewed and signed off

---

← Previous: [99-07 Cross-platform](99-07-cross-platform.md) | ↑ [Index](../README.md) | Next: — (end of plan)
