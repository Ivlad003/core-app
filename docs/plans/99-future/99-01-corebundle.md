# 99-01 .corebundle format + crypto

> **Status:** ⬜ todo (v1.1)
> **Spec:** §4.10 v1.1, §4.10.1 (format), §4.10.2 (secrets crypto)
> **Estimated effort:** 6–8 hours
> **Depends on:** [14-03 .dmg + release checklist](../14-distribution/14-03-dmg-release.md) (MVP shipped)
> **Blocks:** [99-02 Template Gallery](99-02-templates.md)

## Why
Round-trip portability — a user-asked feature. The crypto must be correct (Argon2id + AES-GCM), otherwise data loss or security breach.

## Acceptance criteria
- [ ] **`.corebundle` ZIP layout** (§4.10.1) implemented exactly: `manifest.json`, `snapshot/core.sqlite[.sha256]`, `secrets/secrets.enc[.kdf.json]`, `assets/`, `generated/`, `audit/audit-log.ndjson`, `README.md`.
- [ ] **`manifest.json`** with all required keys: `bundle_format_version`, `core_app_version`, `schema_version`, `exported_at`, `project_id` (stable UUID), `secrets_mode`, `contents`, `checksums`, `compatibility.min_app_version`.
- [ ] **Three secrets modes** (§4.10.2):
  - `none` (default): placeholder refs.
  - `password-encrypted`: Argon2id (`m=64 MiB, t=3, p=4`), salt 16 B random, AES-256-GCM, fresh per-export key derivation, deterministic counter nonce per file.
  - `keychain-bound`: refs only.
- [ ] **Atomic import** (G-P critic): always sandbox temp → validate → swap via `FileManager.replaceItem`.
- [ ] **Schema migration** (G-P4): forward-incompatible bundle → refuse with message; backward — migrator chain with fixture tests.
- [ ] **Pre-import snapshot**: a pre-import SwiftData snapshot is kept for 24h in `~/Library/Application Support/CORE/.snapshots/` for undo.
- [ ] **Import preview**: diff (N actions added / M removed / K changed) before commit; user can abort.
- [ ] **Undo last import**: `File → Undo Last Import` — restore snapshot.
- [ ] **Partial export**: a single Source / Dashboard, not just the entire Project.
- [ ] **Bundle size limits**: warning >100 MB; refuse >2 GB.
- [ ] **CLI**: `core-cli bundle export/import/run --bundle file.corebundle`.

## Implementation notes
- Argon2id: SwiftCrypto or `swift-crypto-x` SPM (Apple has no native API).
- AES-GCM: CryptoKit native.
- ZIP — `swift-zip` SPM with integrity verification.
- Per-machine `keychain-bound` warning: on import — list missing creds + "Re-authenticate Sources" button.

## Tests required
- [ ] Round-trip: export → import → identical state.
- [ ] Crypto: encrypted bundle on another machine with the correct password — decrypts.
- [ ] Crypto: tamper detection (change a byte, GCM auth fails).
- [ ] Migration: v1.0 bundle → v1.1 app — migrator runs.

## Definition of done
- [ ] All AC passed
- [ ] Security audit on crypto (external review preferred)

---

← Previous: [14-03 .dmg + release checklist](../14-distribution/14-03-dmg-release.md) | ↑ [Index](../README.md) | Next: [99-02 Template Gallery →](99-02-templates.md)
