# 99-06 AI Agent Layer preview (v1.2)

> **Status:** ⬜ todo (v1.2 preview)
> **Spec:** §4.15 (full), §9 v1.2
> **Estimated effort:** 8–10 hours
> **Depends on:** [99-05 Plugin API](99-05-plugin-api.md)
> **Blocks:** [99-07 Cross-platform](99-07-cross-platform.md)

## Why
The headline feature — chat-with-API. Differentiator vs everything else on the market (Apidog, Mintlify, Retool — none have it). Architectural prep is already in MVP (caller field, stable IDs).

## Acceptance criteria
- [ ] **Cards as tools**: `Card.toToolDefinition() -> LLMTool` — converts Action schema to JSON-Schema function-calling spec (per provider format).
- [ ] **Agent Chat window** (`⌘⇧A`):
  - Side-panel or separate window.
  - Chat history (per-dashboard scope).
  - Input field with `⌘↵` send shortcut.
  - Output: text response + collapsible "Tool calls" (each tool call → which Card, which params, status).
- [ ] **`AgentSession` actor**:
  - System prompt: list of available cards as tools.
  - User message → LLM → optional tool_calls → CORE executes → results back to LLM → final text response.
  - Multi-turn conversations.
- [ ] **Approval mode**:
  - Default: for destructive methods (POST/PUT/PATCH/DELETE) — modal "Agent wants to execute: {method} {path} with params. Allow?"
  - Buttons: Allow / Always allow for this card / Deny.
  - Read-only (GET) — auto-execute (configurable in Settings → Agent).
- [ ] **Token budget**: a separate monthly cap for the `agent_chat` feature (via 02-04 BudgetTracker with extra `feature` arg).
- [ ] **Per-message audit**: each chat session → AuditLog entries with `caller = 'agent:<agent-id>'` (already prepared in 09-01).
- [ ] **Secret scrub** for agent context: history is redacted before reuse in a new prompt (G-P10 reuse).
- [ ] **Multi-agent**: the user can create several agent configurations ("QA agent", "Customer-success agent") — `Agent` SwiftData model with `allowedCards`, `systemPrompt`, `monthlyBudgetUsd`.

## Implementation notes
- LLM API — re-uses `AIProviderClient` (02-01) with extension for tool-calling (function-calling format).
- OpenAI: `tools` + `tool_choice` params; Anthropic: `tools` + `tool_use`; Ollama: function-calling format.
- Approval modal must not block the event-loop — async/await with Continuation.

## Tests required
- [ ] Unit: Card → toolDefinition serialization for OpenAI/Anthropic/Ollama.
- [ ] Integration: real chat "list charges" → agent finds `GET /charges` card → executes → returns table.
- [ ] Approval: POST tool-call without approval = blocked.

## Definition of done
- [ ] All AC passed
- [ ] Demo video for marketing

---

← Previous: [99-05 Plugin API](99-05-plugin-api.md) | ↑ [Index](../README.md) | Next: [99-07 Cross-platform →](99-07-cross-platform.md)
