# 07-02 Form primitives + debounce

> **Status:** ✅ done
> **Spec:** §4.5 form rendering (string/number/boolean/file)
> **Estimated effort:** 4 hours
> **Depends on:** [07-01 Grid + lazy-mount](07-01-grid-lazy.md)
> **Blocks:** [07-03 Form complex](07-03-form-complex.md)

## Why
Most API parameters are primitives. If primitives are fast and correct — 80% of UX is done.

## Acceptance criteria
- [ ] `FormFieldRenderer` resolves a JSON-Schema property → SwiftUI view:
  - **string** → `TextField`; with `format: "email"|"uri"|"date"|"date-time"|"uuid"|"password"` — specialized variants; `enum: [...]` → `Picker`.
  - **number / integer** → `TextField` with NumberFormatter; `min`/`max`/`multipleOf` → ⨉step UI.
  - **boolean** → `Toggle`.
  - **null** → readonly placeholder "null".
  - **binary / file** → button "Choose file…" (will be in 07-04).
- [ ] **Validation**: on blur and submit — required, pattern (regex), min/max length, enum membership.
- [ ] **Debounce**: validation and re-render — 200ms (G-P16). Required-field marker — instant.
- [ ] Validation errors inline (red `secondaryLabel` under the field).
- [ ] **Default values**: pre-filled from `Card.defaultValues`; "Reset to defaults" button.
- [ ] **Form state isolation**: each Card — its own `@Observable FormState`; changing input in one does NOT re-render its neighbors.
- [ ] **Accessibility**: `accessibilityLabel` on each field (from `summary`).

## Implementation notes
- Don't use reactive frameworks (Combine) for validation — overkill. Direct `@State` + computed valid.
- `format: "password"` — `SecureField` (for cases when an API param expects a password); NOT for credentials (those live in Keychain).
- Pattern validation — `try? Regex(pattern)`; an invalid pattern in the schema → log warning, skip validation.

## Tests required
- [ ] Unit: schema → renderer mapping (table-driven test for all types).
- [ ] Unit: validation — required missing → error; pattern mismatch → error.
- [ ] Performance: 50 fields in one card — typing input in one field does NOT re-render others.

## Definition of done
- [ ] All AC passed
- [ ] Snapshot kit for all primitive types

---

← Previous: [07-01 Grid + lazy-mount](07-01-grid-lazy.md) | ↑ [Index](../README.md) | Next: [07-03 Form complex →](07-03-form-complex.md)
