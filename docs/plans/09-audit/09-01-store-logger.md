# 09-01 Audit store + logger pipeline + redact

> **Status:** ⬜ todo
> **Spec:** §4.6+ storage, §4.6+ redact
> **Estimated effort:** 4 hours
> **Depends on:** [08-04 Binary + errors](../08-execution/08-04-binary-errors.md)
> **Blocks:** [09-02 Retention + disk-full](09-02-retention.md)

## Why
The audit log lives in a separate SQLite store so rotation doesn't block the main store. Pipeline — a redact-pipeline for all payloads (G-P17).

## Acceptance criteria
- [ ] **Audit store**: `~/Library/Application Support/CORE/audit/<project-id>.sqlite`. GRDB or `sqlite3` direct.
- [ ] Schema:
  ```sql
  CREATE TABLE audit_log (
    id BLOB PRIMARY KEY,
    project_id BLOB NOT NULL,
    source_id BLOB,
    action_id BLOB,
    card_id BLOB,
    event_kind TEXT NOT NULL,
    started_at REAL NOT NULL,
    duration_ms INTEGER,
    status_code INTEGER,
    bytes_sent INTEGER,
    bytes_received INTEGER,
    request_id TEXT,
    error TEXT,
    payload_request BLOB,    -- redacted, only if log_payloads = true
    payload_response BLOB,   -- redacted
    caller TEXT NOT NULL     -- 'user' | 'agent:<id>' (§4.15 prep)
  );
  CREATE INDEX idx_started_at ON audit_log(started_at);
  CREATE INDEX idx_source ON audit_log(source_id);
  ```
- [ ] `AuditLogger` actor:
  - `log(_ entry: AuditLogEntry) async`
  - `query(filter: AuditFilter) async -> [AuditLogEntry]`
- [ ] **Redact pipeline for payloads** (G-P17):
  - Headers: mask `Authorization`, `Cookie`, `Set-Cookie`, `X-API-Key`, `X-Auth-Token` → `<REDACTED>`.
  - Body: regex secret-scrub from 04-01 (bearer/apikey/jwt/aws/pem).
  - Body is stored only if `Source.logPayloads = true`; otherwise — null.
- [ ] **Event kinds**: `card_executed`, `auth_refreshed`, `auth_failed`, `orphan_created`, `orphan_resolved`, `bundle_imported`, `revocation_attempted`, `credential_rotated`, plus agent-events for §4.15.

## Implementation notes
- I recommend GRDB for its maturity and Swift API; alternative — direct sqlite3 wrapper.
- Pipeline must be cancellation-safe; if the app closes — pending writes flush in `applicationWillTerminate`.
- `caller` field — `user` by default; in §4.15 will be filled as `agent:<agent-id>`.

## Tests required
- [ ] Unit: redact removes Authorization header.
- [ ] Unit: query by source-id returns only the desired entries.
- [ ] Performance: 10k log entries — query <100ms.

## Definition of done
- [ ] All AC passed
- [ ] Schema migration story (since audit DB is versioned separately from the SwiftData store)

---

← Previous: [08-04 Binary + errors](../08-execution/08-04-binary-errors.md) | ↑ [Index](../README.md) | Next: [09-02 Retention + disk-full →](09-02-retention.md)
