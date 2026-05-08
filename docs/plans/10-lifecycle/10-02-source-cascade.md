# 10-02 Source disconnect/delete cascade + Keychain cleanup

> **Status:** ⬜ todo
> **Spec:** §4.11.2, §4.11.5 cascade, §4.11.7 Keychain
> **Estimated effort:** 3 hours
> **Depends on:** [10-01 Project CRUD](10-01-project-crud.md)
> **Blocks:** [10-03 Card lifecycle + manual Action](10-03-card-action-manual.md)

## Why
Source delete without cascade — orphan creds in Keychain and orphan cards in dashboards.

## Acceptance criteria
- [ ] `SourceRepository.disconnect(_:)`:
  - Preserves Actions and Cards.
  - Best-effort upstream OAuth revocation (05-06).
  - `KeychainService.deleteAll(matching: source-id-query)`.
  - Card UI shows warning "Re-authenticate to use".
- [ ] `SourceRepository.delete(_:, mode:)`:
  - `mode = .cascadeOrphan` (default): cards transition to `orphan` (will be in 10-04).
  - `mode = .cascadeHard`: cards are deleted along with it.
  - Always: Actions, Credentials, Keychain entries → delete.
  - Audit log entries for the Source — retained (not deleted).
- [ ] **Confirmation dialog** (§4.11+):
  - `NSAlert` `.warning`.
  - Informative: "Delete **{Source.name}**? This will delete **Y actions** and **Z cards**. Credentials will be erased from Keychain."
  - "I understand" checkbox required.
  - 3-second cooldown (legacy from project, lighter layer).
  - "Keep cards as orphan" option — radio instead of checkbox.
- [ ] **Cascade matrix** (§4.11.5) implemented exactly: Project→hard, Source→cards orphan-or-hard, Action→card orphan, Card→none, Dashboard→cards-of-this-dashboard hard.
- [ ] **Keychain cleanup**:
  ```swift
  let query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: "com.core.credential",
      kSecAttrAccount as String: "credential:\(credentialUUID)"
  ]
  SecItemDelete(query as CFDictionary)
  ```
  For each Credential (`api_key`, `bearer`, `oauth_access_token`, `oauth_refresh_token`, `basic_password`).
- [ ] `errSecItemNotFound` — not an error.

## Implementation notes
- Use `KeychainService.deleteAll(matching:)` from 00-04.
- Audit log writes `source_disconnected` / `source_deleted` events with cascade-stats.
- Don't block the UI — heavy cascade in a backgroundTask with `ProgressView`.

## Tests required
- [ ] Unit: disconnect preserves cards (as orphan candidates) + drops creds.
- [ ] Unit: delete cascadeHard — nothing remains.
- [ ] Integration: Keychain entries actually erased (not just the ref in SwiftData).

## Definition of done
- [ ] All AC passed
- [ ] Confirmation dialog matches spec UX

---

← Previous: [10-01 Project CRUD](10-01-project-crud.md) | ↑ [Index](../README.md) | Next: [10-03 Card lifecycle + manual Action →](10-03-card-action-manual.md)
