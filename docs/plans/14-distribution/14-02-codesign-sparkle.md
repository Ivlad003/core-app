# 14-02 Code signing + notarization + Sparkle

> **Status:** ⬜ todo
> **Spec:** §5 (Distribution), §7 Auto-update
> **Estimated effort:** 4 hours
> **Depends on:** [14-01 Markdown export](14-01-markdown-export.md)
> **Blocks:** [14-03 .dmg + release checklist](14-03-dmg-release.md)

## Why
Without notarization — Gatekeeper warning. Without Sparkle — the user gets stuck on v0.1 (G-P7).

## Acceptance criteria
- [ ] **Apple Developer ID Application**: certificate provisioned + in the build-machine's Keychain.
- [ ] **Code signing** with hardened runtime:
  - Entitlements file `*.entitlements`:
    - `com.apple.security.network.client` — true (for URLSession).
    - `keychain-access-groups: <TEAM_ID>.com.core.shared`.
    - `com.apple.security.app-sandbox` — false (Developer ID, not MAS).
    - `com.apple.developer.associated-domains: applinks:core.app` (for §05-03 Universal Links).
- [ ] **Notarization**:
  - `notarytool submit` with API key (CI secret).
  - Wait for ticket; staple via `xcrun stapler staple`.
  - Build script:
    ```
    1. archive
    2. export Developer ID-signed .app
    3. zip → submit to notarytool
    4. wait
    5. staple ticket
    6. dmg packaging (14-03)
    ```
- [ ] **Sparkle 2.x** integration:
  - `Sparkle` SPM dep added (00-01).
  - `SUFeedURL` in Info.plist: `https://core.app/appcast.xml`.
  - **EdDSA signing**: `generate_keys` once → public key in Info.plist (`SUPublicEDKey`); private key — secret in CI.
  - `sparkle/bin/sign_update <dmg-file>` produces signature; appcast XML includes signature attribute.
  - In-app: "Settings → Updates → Check now" button + auto-check 24h interval (opt-out).
- [ ] **MAS distribution** — explicitly **deferred to v1.2** (research G-P6).

## Implementation notes
- Notarization can take 5-30 minutes; CI workflow must have a 60 min timeout.
- Sparkle `appcast.xml` host — initially S3 + CloudFront; the `core.app` domain is needed (operational decision).
- EdDSA private key — store in GitHub Actions secret `SPARKLE_EDDSA_PRIVATE_KEY`.

## Tests required
- [ ] Manual: download notarized .app → no Gatekeeper warning.
- [ ] Manual: install old version → Sparkle update prompt → install new version.
- [ ] CI: notarytool submission step idempotent.

## Definition of done
- [ ] All AC passed
- [ ] First public build notarized successfully

---

← Previous: [14-01 Markdown export](14-01-markdown-export.md) | ↑ [Index](../README.md) | Next: [14-03 .dmg + release checklist →](14-03-dmg-release.md)
