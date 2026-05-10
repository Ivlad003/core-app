# 04-05 URL crawler + section picker

> **Status:** ✅ done
> **Spec:** §4.13 (3 modes), §4.13.2+ (section opt-out)
> **Estimated effort:** 4 hours
> **Depends on:** [04-04 Review screen](04-04-review-screen.md)
> **Blocks:** [05-01 Simple auth](../05-auth/05-01-simple-auth.md)

## Why
Vendor documentation is often spread across many pages. Without a crawler, the user has to copy each page manually.

## Acceptance criteria
- [ ] `URLCrawler` actor with:
  - `crawl(seedUrl: URL, mode: CrawlMode, depth: Int) async throws -> [FetchedPage]`
  - Modes: `.singlePage`, `.sitemap`, `.breadthFirst(maxDepth: 1...3)`
- [ ] `FetchedPage` fields: `url`, `htmlRaw`, `contentHash` (SHA-256), `fetchedAt`, `error?`.
- [ ] **robots.txt**: loaded for the host; excludes disallowed paths.
- [ ] **User-Agent**: `CORE/<version> (+https://core.app/bot)` (G-P research macOS).
- [ ] **Rate limit**: 1 req/sec per host, exp backoff on 429.
- [ ] **Same-origin only** for breadth-first; sitemap respects same-origin.
- [ ] **Cache**: per-page key=`SHA-256(url)+SHA-256(content)`; stored in `~/Library/Caches/CORE/crawl/`.
- [ ] **Pre-flight preview UI**:
  - List of URLs (max 100 in preview, "Show all").
  - Per-URL checkboxes (default checked).
  - Estimated tokens + cost.
  - "Proceed" button disabled until "I understand the cost" checkbox.
- [ ] **Section Picker UI** (post-fetch, pre-LLM):
  - Tree-view of `<h1>/<h2>/<h3>` hierarchy.
  - Per-section checkboxes with token-cost.
  - Bulk actions: Select all / Deselect all / Smart select (heuristic: keywords endpoint, request, response, etc.).
  - Footer: updated tokens/cost summary + Extract / Back / Cancel.

## Implementation notes
- `URLSession` with custom `URLSessionConfiguration.httpAdditionalHeaders` for User-Agent.
- `robots.txt` parser — simplified (compatible with Disallow: + User-agent: \*).
- Token estimate per section via the chunker (04-02).

## Tests required
- [ ] Unit: robots.txt parse + filter URLs.
- [ ] Unit: rate-limit (mock URLSession) — never >1 req/sec.
- [ ] Integration: crawl Stripe docs sitemap → ~30 URLs returned.
- [ ] UI test: section picker reflects token-cost updates in real time.

## Definition of done
- [ ] All AC passed
- [ ] Cache TTL 24 hours to skip re-fetching

---

← Previous: [04-04 Review screen](04-04-review-screen.md) | ↑ [Index](../README.md) | Next: [05-01 Simple auth →](../05-auth/05-01-simple-auth.md)
