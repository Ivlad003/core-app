# 03-03 Postman parser

> **Status:** ⬜ todo
> **Spec:** §4.1 (Postman v2.0/v2.1)
> **Estimated effort:** 4 hours
> **Depends on:** [03-02 OpenAPI parser](03-02-openapi-parser.md)
> **Blocks:** [03-04 Source create UI](03-04-source-create-ui.md)

## Why
Postman is the second most popular form of API doc. QA teams (VT-3 vibe-test) expect Postman import.

## Acceptance criteria
- [ ] `PostmanParser` with an API similar to OpenAPI:
  - `parse(_ data: Data) async throws -> ParsedSpec`
- [ ] Support for Postman Collection v2.0 and v2.1.
- [ ] Resolution of collection-level + folder-level + request-level variables: `{{baseUrl}}`, `{{token}}` — mapped to `Source.baseUrl` / Credentials.
- [ ] **Auth**: collection-level → `Source.authScheme`. Per-request auth → `Action.authOverride`.
- [ ] **Not executed**: `pre-request scripts` (JS) and `tests` (JS) — silently skipped with a warning in the import report.
- [ ] **Environments**: separate import flow → `Source.defaultValues` map (per-Action).
- [ ] `body` fields (raw/urlencoded/formdata/file) → corresponding JSON-Schema representations.
- [ ] Dedup `(method, path)` as in OpenAPI.

## Implementation notes
- Distinguish Postman v2.0 vs v2.1 via the `info._postman_schema` URL.
- Mapping a request graph → JSON-schema is non-trivial; keep tests with real collections (Stripe-Postman, GitHub-Postman).
- Don't try to translate JS scripts to Swift — that's out of scope.

## Tests required
- [ ] Unit: Postman v2.0 + v2.1 fixtures parse correctly.
- [ ] Unit: variables `{{baseUrl}}` resolve correctly.
- [ ] Unit: scripts skipped without crash, listed in the warnings array.

## Definition of done
- [ ] All AC passed
- [ ] Import report shows the skipped scripts count

---

← Previous: [03-02 OpenAPI parser](03-02-openapi-parser.md) | ↑ [Index](../README.md) | Next: [03-04 Source create UI →](03-04-source-create-ui.md)
