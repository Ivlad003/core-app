# 11-03 Re-ingest diff UI sheet

> **Status:** ✅ done
> **Spec:** §4.12 (UI)
> **Spec:** §4.12+ UX
> **Estimated effort:** 4 hours
> **Depends on:** [11-02 Transactional apply](11-02-transactional-apply.md)
> **Blocks:** [12-01 Auto-save](../12-persistence/12-01-autosave.md)

## Why
Without a clear UX the user can't make meaningful decisions about what to accept and what to skip. CORE competitors (Stainless, ToolJet) failed at this screen.

## Acceptance criteria
- [ ] `ReIngestDiffSheet` shown after `ReIngestPipeline.run`.
- [ ] Title: "Spec changes — {Source.name}".
- [ ] **4 tabs**: Added (N) / Removed (N) / Changed (N) / Unchanged (N) — counts in tab badge.
- [ ] **Each row**: method (badge) + path + summary + change-badges ("New parameters", "Schema changed", "Removed `param X`" — each badge a different color).
- [ ] **"Removed" rows** with linked Cards: inline hint "Card exists: {Dashboard} → {Card}" + "Pick a replacement…" button (opens rebind picker from §4.5+).
- [ ] **Toolbar over list** (per tab):
  - "Accept all" — bulk accept.
  - "Skip all" — bulk skip.
  - "Review each" — sequential review (`↓`/`↑`/`Space`).
- [ ] **Detail-on-click**: row click expands inline diff (JSON-style, additions green, deletions red).
- [ ] **Footer**:
  - "Apply" (primary, `Return`) — calls `ReIngestApplier.apply`.
  - "Cancel" (`Escape`) — closes sheet, nothing changed.
- [ ] **Atomic UX**: NOTHING changes until Apply.

## Implementation notes
- Counter in tab badge — `NSTabViewItem.image` overlay or custom SwiftUI tab bar.
- Sequential review — focus management via `@FocusState`.

## Tests required
- [ ] UI test: diff with 5 added + 3 removed + 1 changed → counts correct.
- [ ] UI test: cancel → store untouched.
- [ ] Snapshot per tab.

## Definition of done
- [ ] All AC passed
- [ ] Sequential review keyboard navigation works

---

← Previous: [11-02 Transactional apply](11-02-transactional-apply.md) | ↑ [Index](../README.md) | Next: [12-01 Auto-save →](../12-persistence/12-01-autosave.md)
