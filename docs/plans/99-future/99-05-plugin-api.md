# 99-05 Plugin API (v1.2)

> **Status:** ⬜ todo (v1.2)
> **Spec:** §9 v1.2, research G-P19 (Appsmith #2033 — users have been requesting plugins for years)
> **Estimated effort:** 8–10 hours
> **Depends on:** [99-04 Mac App Store distribution](99-04-mas.md)
> **Blocks:** [99-06 AI Agent Layer preview](99-06-ai-agent.md)

## Why
Without a plugin API, CORE will hit an impasse — every non-standard need will pile up as feature requests. Research shows this is the top-3 ask in low-code platforms over 4 years.

## Acceptance criteria
- [ ] **Plugin types** (initial):
  - **Pre-request transform** — transforms URLRequest before execution.
  - **Response renderer** — custom renderer for the card result panel.
  - **Custom auth provider** — a new auth schema beyond §4.3.
  - **Custom test generator** — for §4.14 extensions.
- [ ] **Plugin format**: separate `.plugin` bundle, swift dynamic library + manifest.json.
- [ ] **Sandbox**: plugins run in a separate **XPC service** with restricted entitlements:
  - Network access OK.
  - Filesystem access — read-only, scoped.
  - NO Keychain access (plugins CANNOT read credentials).
  - Comms with main app via a protocol-bound XPC interface.
- [ ] **Plugin manifest**: `name`, `description`, `version`, `author`, `apiVersion`, `signature`.
- [ ] **Signature verification**: all plugins must be signed by Apple Developer ID OR community-signed (via core-app/plugins-registry).
- [ ] **Plugin marketplace**: like Templates Gallery (99-02), GitHub repo `core-app/plugins`.
- [ ] **Settings → Plugins**: list installed with enable/disable toggle, version, author, "Disable + Remove" button.
- [ ] **Documentation**: `docs/plugin-api.md` with API reference + sample plugin.

## Implementation notes
- XPC services — Apple's recommended sandbox approach for extensions.
- Plugin API has a version field — backward compatibility is critical.
- Don't allow plugins to access the UI thread — only via the main app's exposed protocol.

## Tests required
- [ ] Unit: plugin loading + lifecycle.
- [ ] Sample plugin (HMAC auth) works end-to-end.
- [ ] Security: malicious plugin attempts Keychain access → blocked.

## Definition of done
- [ ] All AC passed
- [ ] First 3 official plugins published

---

← Previous: [99-04 Mac App Store distribution](99-04-mas.md) | ↑ [Index](../README.md) | Next: [99-06 AI Agent Layer preview →](99-06-ai-agent.md)
