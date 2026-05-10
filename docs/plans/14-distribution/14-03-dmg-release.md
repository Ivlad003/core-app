# 14-03 .dmg packaging + release checklist

> **Status:** ✅ done
> **Spec:** §5 (Distribution — .dmg), §9 v1.0 release
> **Estimated effort:** 3 hours
> **Depends on:** [14-02 Codesign + Sparkle](14-02-codesign-sparkle.md)
> **Blocks:** [99-01 .corebundle format + crypto](../99-future/99-01-corebundle.md)

## Why
.dmg — the standard macOS install path. Release checklist — so we don't curse "oh I forgot the postinstall script" at v1.0 launch.

## Acceptance criteria
- [ ] **DMG creation script** (`scripts/make-dmg.sh`):
  - Uses `create-dmg` brew package or `hdiutil` direct.
  - Includes a background image with a drop-target arrow to `/Applications/`.
  - DMG signed with Developer ID.
  - Output: `CORE-<version>.dmg`.
- [ ] **Appcast.xml** generator script `scripts/update-appcast.sh`:
  - Reads new DMG.
  - Computes EdDSA signature (sparkle bin).
  - Inserts new `<item>` with version, pubDate, length, signature, release-notes-url.
  - Uploads to S3 / CloudFront for `core.app/appcast.xml`.
- [ ] **Release notes**: per-version markdown in `docs/releases/v<version>.md`.
- [ ] **Release checklist** (manual, in `docs/release-checklist.md`):
  - [ ] All planned tasks for milestone done (per phase folders).
  - [ ] CI green on `main`.
  - [ ] Migration tests pass on prod-like data.
  - [ ] Notarization succeeded.
  - [ ] DMG signed + tested on a clean Mac.
  - [ ] Sparkle update path tested (install N-1, update to N).
  - [ ] Release notes published.
  - [ ] appcast.xml updated.
  - [ ] Telegram / Twitter / etc. announce.
  - [ ] GitHub release tag pushed.

- [ ] **First public release v0.1.0** trigger:
  - Closes MVP (all tasks 00–14).
  - Tag git: `v0.1.0`.

## Implementation notes
- `create-dmg` — a simple brew tool; fallback: hdiutil + scripted layout.
- DMG background image — design later (placeholder OK for first release).

## Tests required
- [ ] Manual: install on fresh macOS 14 VM → app runs.
- [ ] Manual: install on macOS 15 → forward-compat.

## Definition of done
- [ ] All AC passed
- [ ] **MVP RELEASED**

---

← Previous: [14-02 Codesign + Sparkle](14-02-codesign-sparkle.md) | ↑ [Index](../README.md) | Next: [99-01 .corebundle format + crypto →](../99-future/99-01-corebundle.md)
