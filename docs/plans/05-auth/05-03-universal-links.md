# 05-03 Universal Links + custom URL scheme + anti-hijack

> **Status:** ✅ done
> **Spec:** §4.3 OAuth callback redirect URI, G-P3 (anti-hijacking)
> **Estimated effort:** 4 hours
> **Depends on:** [05-02 OAuth PKCE](05-02-oauth-pkce.md)
> **Blocks:** [05-04 Refresh coordinator](05-04-refresh-coordinator.md)

## Why
The custom URL scheme `core://` can be hijacked by a malicious app. Universal Links are Apple's crypto-verified path.

## Acceptance criteria
- [ ] **Universal Links primary**:
  - Created `apple-app-site-association` file at `core.app/.well-known/apple-app-site-association` with content `{"applinks":{"apps":[],"details":[{"appID":"<TEAM_ID>.com.core.app","paths":["/oauth/callback/*"]}]}}`.
  - Associated Domains entitlement in `*.entitlements`: `applinks:core.app`.
  - `onContinueUserActivity(NSUserActivity.activityTypeBrowsingWeb)` handles the inbound URL.
- [ ] **Custom scheme fallback**:
  - `Info.plist` `CFBundleURLTypes`: schema `core`, `LSItemContentTypes` for the UTI.
  - `onOpenURL` handles `core://oauth/callback/<source-id>?code=...&state=...`.
- [ ] **OAuth callback router** (`OAuthCallbackRouter` actor):
  - Parses URL → extracts `source-id`, `code`, `state`.
  - Finds the pending `OAuthFlow` by `source-id`.
  - Hands the callback to the flow.
- [ ] **Anti-hijack checks** (§G-P3 from research):
  - `state` validation (mandatory).
  - `code_verifier` presence (present in Keychain under this source-id).
  - If callback came from `core://` (not Universal Link) AND the custom scheme is registered by another app — warn the user.
- [ ] Audit log records each callback with source / status / hijack-detected.

## Implementation notes
- Testing Universal Links locally requires a real domain. For dev — fall back to the custom scheme via the UNIVERSAL_LINKS_DISABLED build flag.
- Apple caches `apple-app-site-association` aggressively — domain version bumps require waiting several hours.
- Detect-other-app-registered: `LSCopyDefaultApplicationURLForURL` for `core://test` — if it returns a non-CORE bundle → warn.

## Tests required
- [ ] Unit: callback URL parser extracts query params correctly.
- [ ] Unit: state mismatch → reject + audit.
- [ ] Manual: Universal Link from a real browser → app opens.
- [ ] Manual: install a second app with `core://` scheme → CORE detects + alerts.

## Definition of done
- [ ] All AC passed
- [ ] `apple-app-site-association` deployed to the core.app domain (operational requirement)

---

← Previous: [05-02 OAuth PKCE](05-02-oauth-pkce.md) | ↑ [Index](../README.md) | Next: [05-04 Refresh coordinator →](05-04-refresh-coordinator.md)
