# 12-03 Cross-machine fallback UX

> **Status:** ✅ done
> **Spec:** §4.9 (cross-machine)
> **Spec:** §4.10 MVP cross-machine migration, G-P13
> **Estimated effort:** 2 hours
> **Depends on:** [12-02 Snapshots + crash recovery](12-02-snapshots.md)
> **Blocks:** [13-01 Curl + CSV deterministic](../13-test-gen/13-01-curl-csv.md)

## Why
In MVP there is no `.corebundle` — a user who moved their Mac will end up with orphan refs in Keychain. CORE must detect this and guide the user through it in a controlled way.

## Acceptance criteria
- [ ] `CrossMachineDetector` runs on app start after the migration check:
  - `KeychainService.verifyAllRefs(refs:)` — if ≥30% of refs are missing → likely Time Machine restore.
- [ ] **Banner UI** (top of MainWindow):
  - Heading: "⚠ Detected migration to a new Mac"
  - Body: "Credentials are unavailable. Reconfigure auth for each Source."
  - "Review Sources without auth" button → opens a list view with all affected Sources.
  - "Dismiss banner" button (dismiss; reappears on the next detect).
- [ ] **Affected Sources view**:
  - List of Sources with missing creds.
  - Per-row: "Re-authenticate" button → opens §05-XX Credential editor.
  - Status updates in real time — after a successful re-auth the row disappears.
- [ ] **Welcome onboarding** (integration with 01-02): the third card "Import .corebundle" disabled with tooltip "Available in v1.1". Instead — a link "Restore from Time Machine? Read here →" that opens a help-doc.
- [ ] **Help-doc**: `docs/help/cross-machine-migration.md` — markdown with steps.

## Implementation notes
- Detect threshold 30% — to avoid a false-positive on a single missing ref (e.g., user manually deleted a credential).
- Banner doesn't appear when the user has already seen it + dismissed; `UserDefaults.crossMachineDetectedAt` stores the last dismiss time.

## Tests required
- [ ] Unit: detector with 50% missing refs → triggers banner.
- [ ] Unit: detector with 5% missing → no banner.
- [ ] UI test: banner → re-authenticate → row disappears.

## Definition of done
- [ ] All AC passed
- [ ] Help doc written

---

← Previous: [12-02 Snapshots + crash recovery](12-02-snapshots.md) | ↑ [Index](../README.md) | Next: [13-01 Curl + CSV deterministic →](../13-test-gen/13-01-curl-csv.md)
