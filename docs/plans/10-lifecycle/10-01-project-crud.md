# 10-01 Project CRUD + delete confirmation

> **Status:** ✅ done
> **Spec:** §4.11.1, §4.11+ deletion UX
> **Estimated effort:** 3 hours
> **Depends on:** [09-04 Export + nudge](../09-audit/09-04-export-nudge.md)
> **Blocks:** [10-02 Source cascade](10-02-source-cascade.md)

## Why
Project — the root entity. Its lifecycle (create/rename/duplicate/archive/delete) is the foundation for all the other cascade operations.

## Acceptance criteria
- [ ] `ProjectRepository` actor:
  - `create(name: String) async throws -> Project`
  - `rename(_ project: Project, to newName: String) async throws`
  - `duplicate(_ project: Project) async throws -> Project` — deep copy of Sources/Actions/Cards/Dashboards without credentials, without audit.
  - `archive(_ project: Project) async throws` — soft, `archivedAt = now`.
  - `unarchive(_ project: Project) async throws`
  - `delete(_ project: Project, mode: .toTrash | .permanent) async throws`
- [ ] **Trash**: `deletedAt = now`, 30-day retention (will be in 10-04).
- [ ] **Hard delete** with cascade:
  - All Sources → delete (with cascade — will be in 10-02).
  - Audit log file → delete.
  - Snapshots dir → delete.
  - Generated artifacts → delete.
- [ ] **Delete confirmation UI** (§4.11+):
  - `NSAlert` `.critical`:
    - Heading: "Delete project '{name}'?"
    - Informative: "This will permanently delete **X sources**, **Y actions**, and **Z cards**. Credentials in Keychain will be erased."
  - Accessory text field: "Enter the project name to confirm: [{name}]".
  - Checkbox: "I understand that deletion is irreversible" — required.
  - "Delete" button (destructive) is enabled only when:
    1. The entered text matches the name.
    2. 5 seconds have passed (countdown in the button label).
- [ ] **"Delete permanently"** vs Trash: Option+click on "Delete" → bypass Trash.
- [ ] Sidebar — "Archive" Section (collapsible), shows archived projects.

## Implementation notes
- Don't allow creating two projects with the same UUID (sanity check).
- Duplicate — heavy operation (5+ MB store copy for large projects); show `ProgressView`.

## Tests required
- [ ] Unit: rename / duplicate / archive correct.
- [ ] Unit: delete to-Trash preserves data with `deletedAt`.
- [ ] UI test: delete dialog — type name → countdown → button enables.

## Definition of done
- [ ] All AC passed
- [ ] Trash shown in Settings → Storage

---

← Previous: [09-04 Export + nudge](../09-audit/09-04-export-nudge.md) | ↑ [Index](../README.md) | Next: [10-02 Source cascade →](10-02-source-cascade.md)
