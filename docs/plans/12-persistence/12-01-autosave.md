# 12-01 Auto-save + ⌘S + toolbar indicator

> **Status:** ✅ done
> **Spec:** §4.9 (auto-save)
> **Spec:** §4.10 P0 (auto-save + explicit save + indicator)
> **Estimated effort:** 3 hours
> **Depends on:** [11-03 Diff UI](../11-reingest/11-03-diff-ui.md)
> **Blocks:** [12-02 Snapshots + crash recovery](12-02-snapshots.md)

## Why
SwiftData has autosave, but without debounce + explicit save UX the user doesn't trust "is it saved?". A Postman-style indicator is needed.

## Acceptance criteria
- [ ] **Auto-save**: `ModelContext.autosaveEnabled = true` with 500ms debounce via `AutosaveCoordinator`:
  - Observes `ModelContext.didSave` via NotificationCenter.
  - Doesn't save during drag (debounce reset).
  - Atomic transactions for multi-step (drag layout): `try modelContext.transaction { ... }`.
- [ ] **Explicit ⌘S**: forced save() + snapshot point (will be in 12-02).
- [ ] **⇧⌘S "Save All"**: for all open Projects.
- [ ] **Toolbar indicator** in MainWindow:
  - `Saved` (secondaryLabel) — just saved.
  - `Saved N s ago` — countdown counter updates every second.
  - `Unsaved changes` — orange — pending mutations exist.
  - `Saving…` — spinner.
  - `Failed to save` — red + "Retry" button.
- [ ] Title-bar `•` indicator when `Unsaved changes`.
- [ ] **Errors** on save:
  - SQLite-error → retry once with backoff; if it fails again → toolbar red + log.
  - Disk full → blocking alert "Disk full. Free up to save" (intersection with 09-02 audit).

## Implementation notes
- Debounce — `Task.sleep` + cancellation pattern, not Combine.
- "N s ago" counter — Timer every second; pause when window-not-focused (energy savings).

## Tests required
- [ ] Unit: 5 mutations within 500ms → 1 save call.
- [ ] Unit: explicit ⌘S during pending debounce → immediate save.
- [ ] UI test: indicator transitions.

## Definition of done
- [ ] All AC passed
- [ ] Title-bar `•` reflects unsaved state

---

← Previous: [11-03 Diff UI](../11-reingest/11-03-diff-ui.md) | ↑ [Index](../README.md) | Next: [12-02 Snapshots + crash recovery →](12-02-snapshots.md)
