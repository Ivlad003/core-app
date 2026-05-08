# 04-02 HTML normalize + chunking

> **Status:** ⬜ todo
> **Spec:** §4.2 step 2 (HTML normalize), step 3 (chunking)
> **Estimated effort:** 3 hours
> **Depends on:** [04-01 LLM secret-scrub](04-01-llm-secret-scrub.md)
> **Blocks:** [04-03 Extraction + provenance](04-03-extraction-provenance.md)

## Why
Raw HTML from documentation sites contains nav/footer/scripts/comments — everything that inflates token cost and misleads the LLM.

## Acceptance criteria
- [ ] `HTMLNormalizer` (using SwiftSoup):
  - Whitelist `relaxed()` + removal of `<!-- ... -->` comments, `<noscript>`, inline `style=""`, `data-*` attributes.
  - Removal of `<script>`, `<style>`, `<nav>`, `<footer>`, `<header>` blocks entirely.
  - Conversion of tables to Markdown-style to preserve API parameter structure.
  - Optional: keep `<code>` blocks intact (important for prefixes like `bearer ...`, etc.).
- [ ] `Chunker` actor:
  - `chunk(_ normalizedText: String, sectionTree: SectionTree) -> [Chunk]`
  - Chunk size: 3000–5000 tokens (approximated via char-count × 0.25).
  - Preserve heading hierarchy `H1 > H2 > H3` as a prefix on each chunk.
  - Don't split code blocks or tables.
- [ ] `Chunk` struct: `id: UUID`, `text: String`, `sectionPath: [String]`, `originalSpan: TextRange`, `tokenEstimate: Int`.
- [ ] Token estimate: tiktoken-style (for OpenAI), or naive char/4 for other providers.

## Implementation notes
- SwiftSoup parser — `Jsoup.parse(html)`; for large docs (>5MB) — stream via a temp file.
- `tokenEstimate` must be pessimistic (overestimate by 20%) to avoid mid-parse overflow.
- Keep TextRange for §4.2 step 7 provenance.

## Tests required
- [ ] Unit: HTML with comment / script / nav — all removed; code blocks preserved.
- [ ] Unit: chunking a 30K-token document — 6-10 chunks, no code-block splits.
- [ ] Snapshot test: real Stripe API doc HTML → normalized output (regression-protect).

## Definition of done
- [ ] All AC passed
- [ ] Performance: 100KB HTML normalize <100ms

---

← Previous: [04-01 LLM secret-scrub](04-01-llm-secret-scrub.md) | ↑ [Index](../README.md) | Next: [04-03 Extraction + provenance →](04-03-extraction-provenance.md)
