# 03-04 Source create flow UI

> **Status:** ⬜ todo
> **Spec:** §1.1 step 2, §4.1, §4.2
> **Estimated effort:** 4 hours
> **Depends on:** [03-03 Postman parser](03-03-postman-parser.md)
> **Blocks:** [04-01 LLM secret-scrub](../04-llm-extraction/04-01-llm-secret-scrub.md)

## Why
The user needs a simple entry point: paste a URL → see a preview → confirm → Source created.

## Acceptance criteria
- [ ] `NewSourceSheet` — modal sheet invoked from the MainWindow toolbar `+ Add Source`.
- [ ] Radio selection of type: **OpenAPI URL** / **OpenAPI file** / **Postman file** / **Text/HTML** (will be in §4.2 — disabled with hint for now).
- [ ] **OpenAPI URL** flow:
  - TextField with URL validation (https-only by default; http with a warning).
  - "Preview" button → fetches + parses + shows summary (N endpoints, detected auth schemes).
  - "Import" button → creates the Source via the repository.
- [ ] **File** flow:
  - `NSOpenPanel` filter `.json,.yaml,.yml`.
  - Same preview + import.
- [ ] **Progress + cancel**: long parsing — `ProgressView` with a Cancel button (`Task.cancel()`).
- [ ] **Error**: invalid content — error banner with "Retry" / "Try as text (LLM)" buttons.
- [ ] After successful import: the sheet closes, the sidebar selects the new Source, and opens the §4.4 picker (06-01).

## Implementation notes
- URL validation — `URLComponents` (not regex).
- Don't block the UI during parsing — backgroundTask + progress.
- "Try as text" reuses the same sheet, switching to the §4.2 flow.

## Tests required
- [ ] UI test: create Source via OpenAPI URL → sidebar updates.
- [ ] Snapshot empty / preview / error states.
- [ ] Manual: cancel mid-parse → no Source created, no leaked Task.

## Definition of done
- [ ] All AC passed
- [ ] Toolbar `+` button in MainWindow

---

← Previous: [03-03 Postman parser](03-03-postman-parser.md) | ↑ [Index](../README.md) | Next: [04-01 LLM secret-scrub →](../04-llm-extraction/04-01-llm-secret-scrub.md)
