# 07-05 Multi-dashboard + display overrides

> **Status:** ✅ done
> **Spec:** §4.5 multi-dashboard, card display name override
> **Estimated effort:** 3 hours
> **Depends on:** [07-04 Form binary + JSON-fallback](07-04-form-binary.md)
> **Blocks:** [08-01 Engine actor](../08-execution/08-01-engine-actor.md)

## Why
A single Project often has several logical slices (production / staging, client A / client B). Multi-dashboard reflects that.

## Acceptance criteria
- [ ] CRUD on Dashboard:
  - Create: "New Dashboard…" → name input → empty grid.
  - Rename: inline in the sidebar.
  - Duplicate: deep copy of all Cards (including defaults).
  - Delete: confirmation with cascade to cards (10-04).
- [ ] **Tab bar** for dashboards at the top of the content area; ⌘1, ⌘2, ... shortcuts.
- [ ] **Display name override**: per-Card. In the card header — pencil icon → inline edit.
- [ ] **Card defaults**: per-Card `defaultValues: Data` saved; "Reset" button in the form.
- [ ] **Move card to dashboard**: contextual menu → submenu with the list of dashboards.
- [ ] **Cross-dashboard search** (deferred to v1.2 §9 roadmap): not in MVP, but the architecture is ready via global Action search.

## Implementation notes
- Tab persistence — `Project.activeDashboardId`.
- Drag a card between dashboards via the tab-bar drop target.
- Sidebar shows Dashboards as a collapsible section (next to Sources).

## Tests required
- [ ] UI test: create + rename + delete dashboard.
- [ ] UI test: ⌘N etc. tab shortcuts working.
- [ ] Unit: duplicate creates new Card UUIDs (not shared).

## Definition of done
- [ ] All AC passed
- [ ] Display name persistence across restart

---

← Previous: [07-04 Form binary + JSON-fallback](07-04-form-binary.md) | ↑ [Index](../README.md) | Next: [08-01 Engine actor →](../08-execution/08-01-engine-actor.md)
