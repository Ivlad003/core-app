# 02-02 Provider settings UI

> **Status:** ⬜ todo
> **Spec:** §4.9+ (UX)
> **Estimated effort:** 4 hours
> **Depends on:** [02-01 Provider abstraction](02-01-provider-abstraction.md)
> **Blocks:** [02-03 Test connection](02-03-test-connection.md)

## Why
The user needs a convenient UI to enter a key, pick a model, and see the status. Without it, LLM features are unavailable.

## Acceptance criteria
- [ ] Settings → AI tab: sidebar with providers (OpenAI / Anthropic / Ollama / Custom) + status badge "Configured" / "Not configured".
- [ ] For each provider, a form on the right:
  - **API Key** — `SecureField`, masked; "Edit key" button unlocks editing.
  - **Base URL** — TextField with per-kind defaults.
  - **Model** — Picker with auto-fetched list (will be in 02-03), plus manual entry fallback.
  - **Monthly budget (USD)** — `Stepper` + TextField; empty = no cap.
  - "Test connection" button (will be in 02-03 — stub for now).
  - Status indicator (will come with the 02-04 budget bar).
- [ ] Per-feature override section (at the bottom of the tab): "Parsing: {provider}", "Test gen: {provider}" — picker of configured providers.
- [ ] Empty-state banner if no provider is configured: "No provider configured. LLM features will be unavailable".
- [ ] Saving the key: writes to the Keychain via `KeychainService.save`, updates `AIProvider.keychainKeyRef`. Old value `SecItemUpdate` (rotation).
- [ ] UI shows only the last 4 characters of the key.

## Implementation notes
- VoiceOver labels (research G-P from research-macos-platform).
- `SecureField` macOS 14+ supports copy-protection — don't allow copying the key from the UI.
- Handle failed save (Keychain entitlement issue) — alert "Failed to save key. Check Keychain Access in System Settings".

## Tests required
- [ ] UI test: enter key → reveal-in-Settings shows `••••<last4>`.
- [ ] Snapshot empty / configured states.
- [ ] Unit: edit-key UI generates `SecItemUpdate` (mock KeychainService).

## Definition of done
- [ ] All AC passed
- [ ] Integrated with the 02-01 router

---

← Previous: [02-01 Provider abstraction](02-01-provider-abstraction.md) | ↑ [Index](../README.md) | Next: [02-03 Test connection →](02-03-test-connection.md)
