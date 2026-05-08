# 03-01 Source model + persistence

> **Status:** ⬜ todo
> **Spec:** §3, §8 (Source, Action)
> **Estimated effort:** 3 hours
> **Depends on:** [02-04 Budget tracker](../02-ai-providers/02-04-budget-tracker.md)
> **Blocks:** [03-02 OpenAPI parser](03-02-openapi-parser.md)

## Why
Source is the core entity that Actions, Credentials, and Cards attach to. Before writing parsers — there must be a clear model + repository.

## Acceptance criteria
- [ ] `Source` (SwiftData) finalized per §8 + added: `serverVariants: [ServerVariant]`, `revocationEndpoint: String?`, `oauthDiscoveryUrl: String?`, `userAgent: String?`.
- [ ] `Action` finalized: `serverVariants: [String]`, `sourceSpan: SourceSpan?` (for G-P11 provenance).
- [ ] `SourceRepository` actor with API:
  - `create(kind: SourceKind, baseUrl: String, rawInput: String) async throws -> Source`
  - `update(_ source: Source) async throws`
  - `delete(_ source: Source, mode: DeleteMode) async throws` (cascade rules — will be in 10-02)
  - `disconnect(_ source: Source) async throws`
- [ ] Uniqueness: two Sources in one Project may share the same `baseUrl`, but `name` disambiguates.
- [ ] `parsedPayload` is stored as gzip-encoded JSON Data (for 10MB+ Postman collections).

## Implementation notes
- `Action.requestSchema`/`responseSchema` — gzip JSON; don't use raw `Data` for large schemas — the store will balloon.
- Repository returns a `Source` with context but doesn't expose `ModelContext` outside — UI uses `@Query`.
- `revocationEndpoint` will be filled in 05-06 from OpenAPI specs.

## Tests required
- [ ] Unit: round-trip create and fetch.
- [ ] Unit: gzip compression/decompression for `parsedPayload` works.
- [ ] Migration test: SchemaV1 without `serverVariants` → SchemaV2 with it.

## Definition of done
- [ ] All AC passed
- [ ] Repository injected via `@Environment` into views

---

← Previous: [02-04 Budget tracker](../02-ai-providers/02-04-budget-tracker.md) | ↑ [Index](../README.md) | Next: [03-02 OpenAPI parser →](03-02-openapi-parser.md)
