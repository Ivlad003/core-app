# 03-02 OpenAPI parser

> **Status:** ⬜ todo
> **Spec:** §4.1
> **Estimated effort:** 4 hours
> **Depends on:** [03-01 Source model](03-01-source-model.md)
> **Blocks:** [03-03 Postman parser](03-03-postman-parser.md)

## Why
OpenAPI is the most popular API-doc format. CORE must parse 3.0 and 3.1 with `$ref` resolution.

## Acceptance criteria
- [ ] `OpenAPIParser` actor:
  - `parse(_ data: Data) async throws -> ParsedSpec` (Source candidate + Actions[])
  - `validate(_ data: Data) async -> ValidationResult` (for UI preview before import)
- [ ] Support for OpenAPI 3.0.x and 3.1.x (via swift-openapi-generator).
- [ ] Resolution of **internal `$ref`s** (intra-section + cross-section).
- [ ] **External `$ref`s** — warning, not failure; the user chooses to inline-resolve or skip.
- [ ] Extract `securitySchemes` → `Source.authScheme` (proposed scheme, the user confirms in §05).
- [ ] Extract `tags`, `operationId`, `summary`, `description` → `Action`.
- [ ] Dedup `(method, path)` — operations from different `servers` merge via `Action.serverVariants`.
- [ ] Polymorphic schemas: `oneOf`/`anyOf`/`allOf` are stored as-is in `Action.requestSchema` (rendering — in 07-03).
- [ ] **Error states**: invalid YAML/JSON, unsupported version → structured error with the hint "Imported as text via LLM?" (refers to §4.2).

## Implementation notes
- `swift-openapi-generator` has a parser core; use its `OpenAPIDocument` model.
- YAML parser — `Yams`; add as an SPM dep in 00-01.
- Large specs (>5 MB) — parse in a background Task, the UI shows a `ProgressView`.

## Tests required
- [ ] Unit: real fixture specs (Petstore 3.0, Stripe 3.1, GitHub) — succeed.
- [ ] Unit: malformed JSON → structured error with line+col.
- [ ] Performance: 200 endpoints parsed <3 s (NFR §5).

## Definition of done
- [ ] All AC passed
- [ ] Snapshot test for 3 fixtures verifies `Action[]` count + first fields

---

← Previous: [03-01 Source model](03-01-source-model.md) | ↑ [Index](../README.md) | Next: [03-03 Postman parser →](03-03-postman-parser.md)
