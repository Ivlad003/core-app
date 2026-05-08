# 09-02 Retention + disk-full handler

> **Status:** ⬜ todo
> **Spec:** §4.6+ defaults + disk-full
> **Estimated effort:** 3 hours
> **Depends on:** [09-01 Store + logger](09-01-store-logger.md)
> **Blocks:** [09-03 UI three-pane](09-03-ui-filters.md)

## Why
Audit logs grow. In the VT-4 vibe-test, 600 MB of logs + 8 GB free disk = freeze. Retention + disk-full handling — must-have.

## Acceptance criteria
- [ ] `RetentionPolicy`:
  - `maxSizeMb: Int = 100`
  - `maxAgeDays: Int = 90`
  - `strategy: .fifo` (only option in MVP)
- [ ] Per-project policy override; default — global.
- [ ] **Rotation trigger**: on startup + every 24h (Timer); + ad-hoc after every 1000 inserts.
- [ ] FIFO: `DELETE FROM audit_log WHERE started_at < ? OR (cumulative size > maxSizeMb)` — optimized query.
- [ ] **Disk-full**:
  - INSERT returns `SQLITE_FULL` or `ENOSPC` → set `auditPaused = true` (in-memory).
  - Banner at app top: "Audit log paused — disk full".
  - "Free up" button → opens Settings → Storage → Audit log management.
  - Cards execute normally (execute is not blocked).
  - After a successful INSERT (free space found) → resume + dismiss banner.
- [ ] Settings → Storage → Audit log:
  - Per-project tab with sliders: max size (10–10240 MB), max age (1–365 days).
  - "Clear all logs for this Project" button (with confirmation).
  - Export all entries as NDJSON / CSV (will be in 09-04).

## Implementation notes
- SQLite `pragma page_count + page_size` to calculate current size.
- Disk-full detection: `SQLITE_FULL = 13`, `ENOSPC = 28`.
- On rotation, the log entry "retention_executed: deleted N entries" — yet-another audit entry (recursive but bounded).

## Tests required
- [ ] Unit: FIFO removes the oldest when size > max.
- [ ] Unit: disk-full simulation → auditPaused=true.
- [ ] Unit: re-insert after free space → auditPaused=false.

## Definition of done
- [ ] All AC passed
- [ ] Banner UI implemented + tested

---

← Previous: [09-01 Store + logger](09-01-store-logger.md) | ↑ [Index](../README.md) | Next: [09-03 UI three-pane →](09-03-ui-filters.md)
