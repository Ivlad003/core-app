# 09-04 Audit export + debug-nudge

> **Status:** ✅ done
> **Spec:** §4.6+ export, debug-nudge
> **Estimated effort:** 3 hours
> **Depends on:** [09-03 UI three-pane](09-03-ui-filters.md)
> **Blocks:** [10-01 Project CRUD](../10-lifecycle/10-01-project-crud.md)

## Why
Audit export — for compliance / sharing with support. Debug-nudge — so a user who is debugging doesn't have to dig through Settings.

## Acceptance criteria
- [ ] **Export toolbar button** in the Audit window:
  - Sheet "Export Audit Log…" with selection: NDJSON / CSV.
  - Range: "Current filters (N records)" / "All (M records)".
  - "Include payloads" option (off by default, with warning "May contain PII").
  - "Export…" button → `NSSavePanel` → file in `~/Downloads/`.
- [ ] **Debug-nudge** in the Card result panel (integration with 08-04 error UX):
  - On `4xx`/`5xx`/network error AND `Source.logPayloads = false`:
  - Inline-prompt: "Couldn't determine the cause from metadata. Enable payload logging for **{Source.name}** for 1 hour?"
  - Buttons: "Enable for 1 hour" (primary) / "Not now" / "Don't ask again for this Source".
  - On confirm: `Source.logPayloads = true` temporarily, `Source.logPayloadsExpiresAt = now + 3600`.
  - Background `auto-revert` timer after expiry (per-app-launch + on `applicationWillTerminate`).
  - Badge in Source row: "🔍 payload logging on (47m left)".
- [ ] **Don't ask again**: `Source.suppressDebugNudge = true`. Reset on creds rotation (05-06) or refresh-spec (11-x).

## Implementation notes
- NDJSON — line-delimited JSON; stream it, don't buffer everything.
- CSV — escape `"` correctly; columns = all fields + redacted-payload columns.
- Auto-revert timer works even during sleep — use `Date.distantFuture` calculations, not Timer.

## Tests required
- [ ] Unit: NDJSON export — line-by-line valid JSON.
- [ ] Unit: auto-revert timer fires after 1 hour.
- [ ] UI test: debug-nudge appears + confirm activates payload logging.

## Definition of done
- [ ] All AC passed
- [ ] Export works for 10k+ records

---

← Previous: [09-03 UI three-pane](09-03-ui-filters.md) | ↑ [Index](../README.md) | Next: [10-01 Project CRUD →](../10-lifecycle/10-01-project-crud.md)
