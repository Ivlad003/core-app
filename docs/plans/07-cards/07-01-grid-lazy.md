# 07-01 Dashboard grid + lazy-mount

> **Status:** ⬜ todo
> **Spec:** §4.5 (12-col grid + lazy-mount + virtualization), G-P5
> **Estimated effort:** 4 hours
> **Depends on:** [06-01 Action picker](../06-action-selection/06-01-action-picker.md)
> **Blocks:** [07-02 Form primitives](07-02-form-primitives.md)

## Why
A Dashboard with 100+ cards without virtualization freezes scroll/edit (research P3 Hoppscotch, Appsmith). Lazy-mount is critical.

## Acceptance criteria
- [ ] `Dashboard` (SwiftData) finalized per §8 + fields: `gridColumns: Int = 12`, `cardOrder: [UUID]`.
- [ ] `Card` finalized per §8 + `position: GridPosition {x, y, w, h}`.
- [ ] `DashboardView`: `LazyVGrid` with 12 adaptive columns.
- [ ] **Lazy-mount**: off-screen cards keep only `header + badge`. The form body mounts on `.onAppear`. (`if visibleRange.contains(card.position.y) { CardBodyView() } else { CardHeaderOnlyView() }`).
- [ ] **Drag & resize**:
  - Drag — moves the card, snaps to grid.
  - Resize handle — bottom-right; resize step = grid cell.
  - On collisions — push-aside algorithm (other cards bump out of the way).
- [ ] **Persistence**: layout saved via debounced auto-save (12-01).
- [ ] **Soft cap 300 cards**: warning banner "This dashboard has >300 cards. Consider splitting it." (research G-P5).
- [ ] Performance NFR: 100 cards 60 FPS scroll, cold-open <1.5 s to interactive.

## Implementation notes
- Don't use third-party drag-resize libs — DragGesture + GeometryReader are enough.
- `LazyVGrid` itself handles window-based loading, but requires a stable `.id(card.id)`.
- Each Card — its own `@Observable` view-model; no shared state with neighbors.
- `CardBodyView` — placeholder until 07-02 builds the form.

## Tests required
- [ ] Performance test: 200 cards scroll — frame rate >55 FPS.
- [ ] UI test: drag card → release → position persists.
- [ ] UI test: resize card → other cards push aside correctly.
- [ ] Snapshot dashboards: empty / 5 cards / 100 cards / soft-cap-banner.

## Definition of done
- [ ] All AC passed
- [ ] Layout persistence verified across app restart

---

← Previous: [06-01 Action picker](../06-action-selection/06-01-action-picker.md) | ↑ [Index](../README.md) | Next: [07-02 Form primitives →](07-02-form-primitives.md)
