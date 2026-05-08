# 07-04 Form binary + JSON-fallback

> **Status:** ⬜ todo
> **Spec:** §4.5 binary + JSON fallback
> **Estimated effort:** 3 hours
> **Depends on:** [07-03 Form complex](07-03-form-complex.md)
> **Blocks:** [07-05 Multi-dashboard](07-05-multi-dashboard.md)

## Why
File uploads (image, PDF, CSV for §4.14 fixtures) are a common use case (Stripe receipts, ClickUp attachments). Plus a universal JSON fallback for all edge schemas.

## Acceptance criteria
- [ ] **binary / file** field:
  - "Choose file…" button → `NSOpenPanel`.
  - Show selected: filename + size + content-type icon.
  - Clear button.
  - File path — security-scoped bookmark if not in sandbox; absolute path if MVP non-sandboxed.
  - Default: only multipart-compatible content types accepted; default filter — all.
- [ ] **multipart/form-data**: post-card execute (08-02) renders correctly with file fields.
- [ ] **JSON-editor fallback**:
  - For any field with `Card.useJsonEditor = true` (user override) OR for recursion-depth fallback (07-03).
  - Monaco-style or a `CodeEditor` SPM package.
  - Real-time JSON syntax validation (red squiggle).
  - Schema validation on blur + submit.
- [ ] User override: on each Card — toolbar button "Switch to JSON view" (for the whole body) and back.
- [ ] **Drag-drop file** onto a Card — auto-attach to the first `binary` field.

## Implementation notes
- Security-scoped bookmarks are needed for the future MAS build. For Developer ID MVP — a simple `URL(fileURLWithPath:)` is enough.
- `CodeEditor` SPM package — `mnghemiou/CodeEditor` or similar; add it in 00-01.
- Don't load the binary file into memory until execute; store the URL, read stream-style in 08-02.

## Tests required
- [ ] Unit: file field validation (required + max size).
- [ ] Unit: JSON-editor validation on malformed JSON.
- [ ] UI test: drag-drop file → field populated.

## Definition of done
- [ ] All AC passed
- [ ] JSON view round-trip (form ↔ JSON) zero data loss

---

← Previous: [07-03 Form complex](07-03-form-complex.md) | ↑ [Index](../README.md) | Next: [07-05 Multi-dashboard →](07-05-multi-dashboard.md)
