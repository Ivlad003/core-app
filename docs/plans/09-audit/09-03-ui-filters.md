# 09-03 Audit log UI (three-pane)

> **Status:** ✅ done
> **Spec:** §4.6+ viewing UI
> **Estimated effort:** 4 hours
> **Depends on:** [09-02 Retention + disk-full](09-02-retention.md)
> **Blocks:** [09-04 Export + nudge](09-04-export-nudge.md)

## Why
Without a UI, the audit log is just debug-slang. Users (especially QA Yuri from vibe-test) must quickly find failing requests.

## Acceptance criteria
- [ ] `AuditLogWindow` — separate `Window` (id: `audit-log`), `⇧⌘L` shortcut from MainWindow `Commands`.
- [ ] Min size 900×600. `NSSplitView`-style layout.
- [ ] **Left pane — filters** (220 pt fixed):
  - Source picker (multi-select)
  - Action picker (filtered by selected Source)
  - Status picker: All / 2xx / 4xx / 5xx / Network error
  - DatePicker "From" / "To"
  - Free-text search (path, error, request-id)
  - "Reset filters" button
- [ ] **Center — table**:
  - Columns: timestamp, Source, method+path, status, latency.
  - Sortable on all.
  - 4xx/5xx — red secondaryLabel.
  - Lazy-load (100 entries on scroll).
  - Double-click or Return → expand right pane.
- [ ] **Right — details**:
  - Sections: Meta (started_at, duration, status, requestId), Headers (request/response), Body (request/response — only if `log_payloads`), Error trace.
  - JSON syntax highlight.
- [ ] **Footer**: "Showing N of M records" | "Used: X MB" | "Manage storage…" button.

## Implementation notes
- SwiftUI `Table` with custom row rendering.
- Filters debounced 200ms.
- Right pane lazy-loads payload body (not before click).

## Tests required
- [ ] UI test: filter by status → list updates.
- [ ] UI test: 10k records — scroll smooth.
- [ ] Snapshot: empty / filtered / detail-open states.

## Definition of done
- [ ] All AC passed
- [ ] ⇧⌘L opens window from anywhere

---

← Previous: [09-02 Retention + disk-full](09-02-retention.md) | ↑ [Index](../README.md) | Next: [09-04 Export + nudge →](09-04-export-nudge.md)
