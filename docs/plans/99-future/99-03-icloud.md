# 99-03 iCloud Drive sync (v1.1)

> **Status:** ⬜ todo (v1.1)
> **Spec:** §4.10.6 (v1.1 iCloud)
> **Estimated effort:** 4 hours
> **Depends on:** [99-02 Template Gallery](99-02-templates.md)
> **Blocks:** [99-04 Mac App Store distribution](99-04-mas.md)

## Why
iCloud Drive — the easiest way to move .corebundle files between Macs without email/AirDrop friction. Not full sync (that's v2.0), just a storage location.

## Acceptance criteria
- [ ] iCloud Drive container provisioned: `iCloud.com.core.app`.
- [ ] **Settings → Storage → Sync section**:
  - Toggle "Save bundles to iCloud Drive".
  - Path: `~/Library/Mobile Documents/iCloud~com~core~app/Documents/Bundles/`.
  - If iCloud Drive isn't enabled in the system → toggle disabled with hint "Enable iCloud Drive in System Settings".
- [ ] **Default save target**:
  - If toggle ON → `File → Save As Bundle…` defaults to the iCloud path.
  - Inherits in `File → Export…` for new bundles.
- [ ] **Security**:
  - A bundle with `secrets_mode != password-encrypted` — CANNOT be saved to iCloud (UI blocks). Banner "Encrypt with password to use iCloud".
  - A bundle with `secrets_mode = none` (stripped) — OK for iCloud.
  - Encrypted bundles — OK with a warning about password strength.
- [ ] **NOT used**: `NSPersistentCloudKitContainer` for the main store (research G-P about merge conflicts). iCloud — only for bundles, not for the live SwiftData store.
- [ ] **Background sync**: macOS handles iCloud Drive natively; CORE just writes to the path.

## Implementation notes
- iCloud Drive container provisioning: Xcode → Signing & Capabilities → iCloud → CloudKit OFF, Documents ON.
- `URL.iCloudDocumentsContainer` API.
- If a sync conflict happens (because another Mac wrote the same filename) — macOS shows a `(2)` suffix; CORE detects this and renames in the UI.

## Tests required
- [ ] Unit: bundle save to iCloud path.
- [ ] Manual: write bundle on Mac A → read it on Mac B via iCloud.
- [ ] Validation: stripped bundle + iCloud OK; plain `none` + iCloud blocked.

## Definition of done
- [ ] All AC passed
- [ ] Tested across 2 physical Macs

---

← Previous: [99-02 Template Gallery](99-02-templates.md) | ↑ [Index](../README.md) | Next: [99-04 Mac App Store distribution →](99-04-mas.md)
