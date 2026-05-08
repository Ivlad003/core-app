# 06-01 Action picker UI

> **Status:** ⬜ todo
> **Spec:** §4.4
> **Estimated effort:** 4 hours
> **Depends on:** [05-06 Rotation + revocation](../05-auth/05-06-rotation-revocation.md)
> **Blocks:** [07-01 Grid + lazy-mount](../07-cards/07-01-grid-lazy.md)

## Why
This is where the user decides which Actions become Cards. It must scale to 200+ Actions with filters and bulk selection.

## Acceptance criteria
- [ ] `ActionPickerView` — separate Scene or large sheet, fullscreen-friendly.
- [ ] Layout: left panel — Source filter (multi-select), Tag filter (multi-select); center — Actions table; right (optional) — preview pane of the selected Action.
- [ ] Table columns: checkbox / Method (badge) / Path / Summary / Tags / Source / origin.
- [ ] **Sortable** by all columns; default: Source → Method → Path.
- [ ] **Filters**:
  - Method (multi)
  - Path prefix (text input with autocomplete)
  - Tag (multi, from OpenAPI)
  - Free-text search (matches operationId, summary, description, path)
  - origin (openapi/postman/llm/manual)
- [ ] **Bulk actions toolbar**: "Select all visible", "Deselect all", "Add to dashboard" (opens dashboard picker).
- [ ] Multi-select via ⌘+click + Shift+click.
- [ ] **Persist selection** to `Action.isSelected` via AC.
- [ ] **Preview pane** — Action parameters, prompt for clarification (needed for understanding before selection).
- [ ] On "Add to dashboard" — Cards are created via `CardRepository.create(actionId, dashboardId, position)` (will be in 07-01).

## Implementation notes
- For 200+ rows use `Table` from SwiftUI macOS 13+; not `List` (slow with many columns).
- Free-text search — debounced 200ms.
- Tags filter — gather from all Sources of the current Project.

## Tests required
- [ ] UI test: 200 actions — filters + bulk select <100ms responsive.
- [ ] Snapshot empty / filtered / selected states.

## Definition of done
- [ ] All AC passed
- [ ] Toolbar action "Add to dashboard" integrated

---

← Previous: [05-06 Rotation + revocation](../05-auth/05-06-rotation-revocation.md) | ↑ [Index](../README.md) | Next: [07-01 Grid + lazy-mount →](../07-cards/07-01-grid-lazy.md)
