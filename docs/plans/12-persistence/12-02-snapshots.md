# 12-02 Snapshots + crash recovery

> **Status:** ✅ done
> **Spec:** §4.9 (snapshots)
> **Spec:** §4.10 P0 (snapshots + crash recovery)
> **Estimated effort:** 3 hours
> **Depends on:** [12-01 Auto-save](12-01-autosave.md)
> **Blocks:** [12-03 Cross-machine fallback UX](12-03-cross-machine.md)

## Why
SwiftData store corruption is rare but devastating. Snapshots provide a "Time Machine" button right inside the app + crash-recovery after a non-graceful shutdown.

## Acceptance criteria
- [ ] `SnapshotManager` actor:
  - `createSnapshot(reason: SnapshotReason) async throws -> SnapshotInfo`
  - `listSnapshots(projectId: UUID) -> [SnapshotInfo]`
  - `restore(snapshot: SnapshotInfo) async throws`
- [ ] Snapshots dir: `~/Library/Application Support/CORE/snapshots/<project-id>/`.
- [ ] **Triggers**:
  - Explicit ⌘S → snapshot with reason `.explicitSave`.
  - Daily auto: once per day when the app is idle, reason `.dailyAuto`.
  - Before import / refresh-spec → reason `.preImport`.
  - Before migration (00-02) → reason `.preMigration`.
- [ ] **Retention**:
  - Last 10 explicit-save snapshots (rolling).
  - 30 daily snapshots (1 per day for the past month).
  - Pre-migration / pre-import — keep 7 days, then cleanup.
- [ ] Format: `<timestamp>_<reason>.sqlite.gz` (gzip-compressed copy of the SwiftData store).
- [ ] **Crash recovery**:
  - Clean exit marker: `UserDefaults.lastCleanShutdownAt = Date()` written in `applicationWillTerminate`.
  - On startup: if `lastCleanShutdownAt` is missing or >30 min ago → sheet "Restore unsaved changes?" with the timestamp of the freshest snapshot.
  - Buttons: "Dismiss" (continue with the current store) / "Restore" (replace store with snapshot).
- [ ] **"Project History"** UI: `File → Browse Project History…` → list snapshots with timestamps + reason → preview pane → "Restore" button.

## Implementation notes
- gzip — `Compression.framework`'s `compression_stream`.
- Atomic restore: copy snapshot to temp, validate (SwiftData open + schema check), `FileManager.replaceItem` swap.
- Don't block UI on restore — heavy operation (30 sec for 100MB store) — show ProgressView.

## Tests required
- [ ] Unit: snapshot create + restore round-trip.
- [ ] Unit: retention correctly removes old snapshots.
- [ ] Integration: simulate crash (SIGKILL) → next launch shows recovery sheet.

## Definition of done
- [ ] All AC passed
- [ ] Snapshots dir shown in Settings → Storage

---

← Previous: [12-01 Auto-save](12-01-autosave.md) | ↑ [Index](../README.md) | Next: [12-03 Cross-machine fallback UX →](12-03-cross-machine.md)
