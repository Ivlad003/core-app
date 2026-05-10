# 04-03 LLM extraction + provenance

> **Status:** ✅ done
> **Spec:** §4.2 steps 6–7, G-P11 (provenance)
> **Estimated effort:** 4 hours
> **Depends on:** [04-02 HTML chunking](04-02-html-chunking.md)
> **Blocks:** [04-04 Review screen](04-04-review-screen.md)

## Why
This is the heart of §4.2. The LLM analyzes chunks and returns structured JSON Action[]; provenance prevents hallucinations and lets the user verify the extraction.

## Acceptance criteria
- [ ] `LLMExtractor` actor:
  - `extract(chunks: [Chunk], provider: AIProviderClient) async throws -> ExtractionResult`
  - Concurrency: up to 3 chunks in parallel (rate-limit-aware).
- [ ] **JSON-schema** for LLM output (per-provider adapted):
  ```json
  {
    "type": "object",
    "properties": {
      "candidates": {
        "type": "array",
        "items": {
          "type": "object",
          "properties": {
            "method": { "type": "string", "enum": ["GET","POST",...] },
            "path": { "type": "string" },
            "summary": { "type": "string" },
            "params": { "type": "array", ... },
            "request_body_schema": { "type": "object" },
            "auth_hint": { "type": "string" },
            "source_span": { "type": "string", "description": "exact substring from chunk" }
          },
          "required": ["method","path","source_span"]
        }
      }
    }
  }
  ```
- [ ] **Provenance**: for each candidate verify that `source_span` is present in chunk.text. If not → flag `low_confidence`.
- [ ] **Retry**: rate-limit / network error → exp backoff (2s/4s/8s, max 3 attempts). Other chunks continue in parallel.
- [ ] **Validation + dedup**: candidates through a JSON Schema validator + dedup `(method, path)`.
- [ ] **Budget gate**: before launching, checks `BudgetTracker.wouldExceedBudget` for cost estimation.
- [ ] Rejected candidates are stored in `ExtractionResult.rejected` for the UI debug view.

## Implementation notes
- Pre-prompt secret-scrub (04-01) is applied to EVERY chunk before sending.
- System prompt: strict, with examples of good/bad outputs.
- Token usage records in `BudgetTracker` after every API call.

## Tests required
- [ ] Unit: successful extraction from a sample chunk → correct `Action[]`.
- [ ] Unit: hallucinated candidate (source_span not in chunk) → flagged `low_confidence`.
- [ ] Unit: rate-limit retry works.
- [ ] Integration: real Stripe doc extraction → ≥80% recall on known endpoints.

## Definition of done
- [ ] All AC passed
- [ ] Telemetry: write token usage + cost for every extract run

---

← Previous: [04-02 HTML chunking](04-02-html-chunking.md) | ↑ [Index](../README.md) | Next: [04-04 Review screen →](04-04-review-screen.md)
