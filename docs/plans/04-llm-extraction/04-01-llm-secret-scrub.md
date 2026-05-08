# 04-01 LLM secret-scrub + provider routing

> **Status:** ⬜ todo
> **Spec:** §4.2 step 4, G-P10 (OWASP LLM01:2025)
> **Estimated effort:** 3 hours
> **Depends on:** [03-04 Source create UI](../03-structured-import/03-04-source-create-ui.md)
> **Blocks:** [04-02 HTML chunking](04-02-html-chunking.md)

## Why
Users will paste API docs that often contain real API keys in curl examples. Without secret-scrub, keys leak to the LLM provider.

## Acceptance criteria
- [ ] `SecretScrubber` actor with:
  - `scrub(_ text: String) -> ScrubbedChunk` (text + replacements list)
  - `unscrub(_ chunk: ScrubbedChunk, llmOutput: String) -> String` — restores placeholders to original values (NOT for LLM input, only for post-processing rejected chunks).
- [ ] Regex set (configurable in Settings → Privacy → LLM redaction):
  - `bearer\s+([A-Za-z0-9._-]{20,})` → `bearer <REDACTED:bearer-N>`
  - `(?i)(api[_-]?key|x-api-key|x-auth-token)\s*[:=]\s*['"]?([A-Za-z0-9._-]{16,})` → `$1=<REDACTED:apikey-N>`
  - `AKIA[0-9A-Z]{16}` → `<REDACTED:aws-key-N>`
  - `eyJ[A-Za-z0-9._-]+\.[A-Za-z0-9._-]+\.[A-Za-z0-9._-]+` → `<REDACTED:jwt-N>`
  - `-----BEGIN [A-Z ]+PRIVATE KEY-----[\s\S]+?-----END [A-Z ]+PRIVATE KEY-----` → `<REDACTED:private-key-N>`
- [ ] Audit log writes SHA-256(chunk) before and after scrub (not the content itself).
- [ ] Settings → Privacy → LLM redaction: list of regexes with on/off toggle, "Test against sample text" button.

## Implementation notes
- Don't use `try? Regex(...)` without error-handling — an invalid regex in user config must fail loudly in Settings, not at runtime.
- The numerator `N` — 1, 2, 3 within a single chunk; return via the `Replacements` map.
- Performance: a 100KB chunk should be processed in <50ms.

## Tests required
- [ ] Unit: bearer/apikey/jwt/aws/pem all masked in sample chunks.
- [ ] Unit: false-positive — a 32-byte random string with no context is NOT masked.
- [ ] Performance test.

## Definition of done
- [ ] All AC passed
- [ ] Settings UI works with custom regex

---

← Previous: [03-04 Source create UI](../03-structured-import/03-04-source-create-ui.md) | ↑ [Index](../README.md) | Next: [04-02 HTML chunking →](04-02-html-chunking.md)
