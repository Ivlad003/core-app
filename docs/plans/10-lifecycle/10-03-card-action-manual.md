# 10-03 Card lifecycle + manual Action add

> **Status:** ✅ done
> **Spec:** §4.11.3 Action manual, §4.11.4 Card
> **Estimated effort:** 3 hours
> **Depends on:** [10-02 Source cascade](10-02-source-cascade.md)
> **Blocks:** [10-04 Orphan + Trash](10-04-orphan-trash.md)

## Why
Card-CRUD lets the user manage dashboards. Manual Action add — for cases when an import missed an endpoint.

## Acceptance criteria
- [ ] `CardRepository`:
  - `create(actionId, dashboardId, position) -> Card`
  - `duplicate(_ card)` — same Action, new UUID, position offset (+1, +1).
  - `detach(_ card, to dashboard)` — moves to another Dashboard within this Project.
  - `delete(_ card)` — hard delete with single-step confirmation (lighter).
- [ ] **Manual Action add UI** — sheet "Add Action manually" with fields:
  - Method (Picker)
  - Path (TextField with validation: starts with `/`, no spaces)
  - Summary (TextField)
  - Parameters (repeater: name + in (header/query/path) + type + required + description)
  - Request body schema (JSON-editor)
  - Response schema (JSON-editor)
  - Auth override (none / inherit from Source / specific kind)
  - Source dropdown (must select an existing Source)
- [ ] On save → `Action.origin = 'manual'` + appears in §4.4 picker.
- [ ] **Action soft-delete** (§4.11.3): re-ingest (will be in 11-x) detects missing endpoints → `isDeprecated = true`, `deprecatedAt = now`. Stored for 30 days.
- [ ] **Cleanup task**: daily cron check → `WHERE isDeprecated AND deprecatedAt < now-30d AND not used by any Card` → hard delete.

## Implementation notes
- Path validation regex: `^/[a-zA-Z0-9/_\-{}.]+$`.
- Request/response JSON-schema editor — reuse `CodeEditor` SPM from 07-04.
- Cleanup task — `BackgroundTaskScheduler` or a simple Timer on app start.

## Tests required
- [ ] Unit: manual Action create → appears in picker.
- [ ] Unit: card duplicate creates new UUID.
- [ ] Unit: cleanup task deletes deprecated Actions after 30 days.

## Definition of done
- [ ] All AC passed
- [ ] Manual Add UX: 30-second test for a simple add

---

← Previous: [10-02 Source cascade](10-02-source-cascade.md) | ↑ [Index](../README.md) | Next: [10-04 Orphan + Trash →](10-04-orphan-trash.md)
