# 10-04 Orphan cards + Trash

> **Status:** ✅ done
> **Spec:** §4.5+ orphan, §4.11.6 Trash
> **Estimated effort:** 3 hours
> **Depends on:** [10-03 Card lifecycle + manual Action](10-03-card-action-manual.md)
> **Blocks:** [11-01 Pipeline + matching](../11-reingest/11-01-pipeline-matching.md)

## Why
Orphan cards — critical UX (G-B6). Trash — a necessary safety-net for accidentally deleted projects/sources.

## Acceptance criteria
- [ ] **Orphan card UI** (§4.5+):
  - Visual: dashed red border `strokeStyle(dash: [6, 4]).red.opacity(0.6)`, badge "Action no longer available".
  - Body disabled (`opacity 0.4`).
  - Execute button disabled, label "Unavailable".
  - VoiceOver: "Orphan card, action unavailable".
- [ ] **Context menu**:
  - **Reassign similar action** (`⌘R`) → opens picker (similar Action ranking: same `(method, path)` → same method → similarity score).
  - **Mark as deprecated** → `Card.orphanState = .deprecated`; greyed-out style; not executable.
  - **Delete card** → `NSAlert` `.critical` confirmation.
- [ ] **Rebind picker**:
  - List of available Actions ranked by similarity.
  - Per-row: method+path, summary, similarity score (0–100).
  - User confirms → `Card.actionId = newAction.id`, form-state cleared, defaults reset.
  - Toast: "Check default values — the schema may have changed".
- [ ] **Audit log**: `orphan_created`, `orphan_rebound`, `orphan_marked_deprecated`, `orphan_deleted` events.

- [ ] **Trash** (§4.11.6):
  - Section in Settings → Storage → Trash.
  - List of soft-deleted Projects and Sources with `deletedAt`.
  - Per-row: "Restore" / "Delete permanently".
  - Auto-cleanup after 30 days (background task on startup).

## Implementation notes
- Similarity score: 80% match of path-segments (Levenshtein) + method match = 100, then decay.
- Trash UI — separate Tab in Settings; lazy-load entries.

## Tests required
- [ ] Unit: rebind picker correctly ranks candidates.
- [ ] Unit: Trash auto-cleanup after 30 days.
- [ ] UI test: orphan badge appears after Action delete.

## Definition of done
- [ ] All AC passed
- [ ] Restore from Trash works end-to-end

---

← Previous: [10-03 Card lifecycle + manual Action](10-03-card-action-manual.md) | ↑ [Index](../README.md) | Next: [11-01 Pipeline + matching →](../11-reingest/11-01-pipeline-matching.md)
