# 02-01 AISettings + provider abstraction

> **Status:** ✅ done
> **Spec:** §4.9, §8 (AISettings, AIProvider)
> **Estimated effort:** 4 hours
> **Depends on:** [01-04 Settings shell](../01-app-shell/01-04-settings-shell.md), [00-04 Keychain wrapper](../00-foundations/00-04-keychain-wrapper.md)
> **Blocks:** [02-02 Settings UI](02-02-settings-ui.md)

## Why
LLM extraction (§4.2) and test gen (§4.14) depend on an AI provider. The abstraction enables multi-provider + per-feature override.

## Acceptance criteria
- [ ] Protocol `AIProviderClient`:
  - `func listModels() async throws -> [Model]`
  - `func extract(messages: [ChatMessage], schema: JSONSchema) async throws -> AIResponse`
  - `func costEstimate(promptTokens: Int, completionTokens: Int) -> Double` (USD)
  - `func testConnection() async throws -> ConnectionResult`
- [ ] Implementations: `OpenAIClient`, `AnthropicClient`, `OllamaClient`, `CustomClient` (generic OpenAI-compatible).
- [ ] `AISettings` (SwiftData) saved per §8: `providers: [AIProvider]`, `parsingProviderId: UUID?`, `testGenProviderId: UUID?`.
- [ ] `AIProvider`: `kind: ProviderKind`, `keychainKeyRef: UUID?`, `baseUrl`, `selectedModel`, `monthlyBudgetUsd: Double?`.
- [ ] Provider API keys live in the Keychain via `KeychainService`, not in SwiftData.
- [ ] **Per-feature router**: `func client(for feature: AIFeature) -> AIProviderClient?` — returns nil if not configured.

## Implementation notes
- HTTP via `URLSession` with common error-handling helpers; don't use third-party SDKs (the stack stays light).
- JSON-mode: for OpenAI — `response_format = {"type":"json_schema","json_schema":...}`; for Anthropic — `tool_use` with the matching schema; for Ollama — `format: "json"`.
- Cost data — table in `AIProviderPricing` (built-in defaults, refreshed in future updates).

## Tests required
- [ ] Unit: each ProviderClient serializes the request correctly (JSON snapshot test).
- [ ] Unit: `AISettings.client(for:)` returns nil if the provider is missing.
- [ ] Integration: OpenAI testConnection — real HTTP request with a test key (optional, conditional on env-var).

## Definition of done
- [ ] All AC passed
- [ ] Security: `AIProvider.apiKey` is not serialized by JSONEncoder (test-driven assertion)

---

← Previous: [01-04 Settings shell](../01-app-shell/01-04-settings-shell.md) | ↑ [Index](../README.md) | Next: [02-02 Settings UI →](02-02-settings-ui.md)
