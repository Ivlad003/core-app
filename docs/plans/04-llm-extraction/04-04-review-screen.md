# 04-04 Review screen UI

> **Status:** ⬜ todo
> **Spec:** §4.2 step 8 (Review screen), G-P11
> **Estimated effort:** 4 hours
> **Depends on:** [04-03 Extraction + provenance](04-03-extraction-provenance.md)
> **Blocks:** [04-05 Crawler + section picker](04-05-crawler-sections.md)

## Why
LLM extraction is a draft, not truth. The user must confirm, edit, or reject each candidate.

## Acceptance criteria
- [ ] `ExtractionReviewSheet` is shown after `LLMExtractor.extract` completes.
- [ ] Layout: 3-column structure:
  - Left: list of candidates (filterable: all / accepted / rejected / low_confidence)
  - Center: detailed form for the selected candidate (editable: method, path, summary, params, request_body, auth_hint)
  - Right: "Source span" — original chunk fragment (collapsible), with the `source_span` highlighted
- [ ] Actions on a candidate:
  - **Accept** (default for high-confidence)
  - **Edit** (inline form modify)
  - **Reject** (toggle, can be reverted)
  - **Add manually** — new Action from an empty form
- [ ] Bulk actions toolbar: "Accept all high-confidence" / "Reject all low-confidence" / "Mark for review".
- [ ] Footer: "Save N actions to Source" (primary) / "Cancel" / "Save & open dashboard picker".
- [ ] On Save: actions go into the Source with `origin = 'llm_extracted'` (or `'manual'` for manually added ones).
- [ ] Rejected candidates are stored in Source.rejectedExtractions (for analytics).

## Implementation notes
- `low_confidence` — red badge + tooltip "LLM couldn't accurately bind the endpoint to the text".
- Source span highlighting — yellow (background) in plain text with a link to the section.
- VoiceOver: candidates list as AXList, ⌘↑/↓ for navigation.

## Tests required
- [ ] UI test: extract → review → accept all → save → actions in Source.
- [ ] Snapshot with variants ([0 candidates], [10 candidates with 3 low_confidence], [edited candidate]).
- [ ] Unit: bulk accept-all-high-confidence filters correctly.

## Definition of done
- [ ] All AC passed
- [ ] Integration with 03-04 Source create UI

---

← Previous: [04-03 Extraction + provenance](04-03-extraction-provenance.md) | ↑ [Index](../README.md) | Next: [04-05 Crawler + section picker →](04-05-crawler-sections.md)
