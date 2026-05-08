# 02-03 Test connection + model picker auto-fetch

> **Status:** ⬜ todo
> **Spec:** §4.9 (test connection per provider), §4.9+ UX
> **Estimated effort:** 3 hours
> **Depends on:** [02-02 Settings UI](02-02-settings-ui.md)
> **Blocks:** [02-04 Budget tracker](02-04-budget-tracker.md)

## Why
Test connection validates credentials before the user starts spending tokens on parsing. Auto-fetching models removes 80% of the friction (no need to copy model names manually).

## Acceptance criteria
- [ ] "Test connection" button calls `provider.testConnection()` (from the 02-01 abstraction).
- [ ] On click: spinner inline; result:
  - Success: "✓ Connected. Models found: N. Latency: X ms" (green)
  - Auth error: "✗ Invalid key" (red) tied to the API Key field
  - Network error: "⚠ Unreachable. Check Base URL" (yellow)
  - Rate limit: "⚠ 429 — try later" (yellow)
- [ ] Auto-fetch models after a successful test: `listModels()` populates the Model Picker. Cached for 1 hour in memory.
- [ ] Manual model entry: if the provider returns no list (Ollama without `/api/tags`) — fall back to text input with the warning "Verify the model name manually".
- [ ] Test button with a 3-second cooldown (anti-spam).

## Implementation notes
- OpenAI: `GET /v1/models` returns the list; filter by the current user tier (read-only filter, GPT-3.5/4/4o/o1).
- Anthropic: hardcoded list (the Claude API has no list-models endpoint in MVP); support the latest 5 models.
- Ollama: `GET /api/tags`.
- Custom: `GET /v1/models` (OpenAI-compatible).

## Tests required
- [ ] Unit: testConnection returns the correct `ConnectionResult` for each status code.
- [ ] Integration (optional): live tests with env-var keys on CI on a cron.

## Definition of done
- [ ] All AC passed
- [ ] Cooldown works (manually verified)

---

← Previous: [02-02 Settings UI](02-02-settings-ui.md) | ↑ [Index](../README.md) | Next: [02-04 Budget tracker →](02-04-budget-tracker.md)
