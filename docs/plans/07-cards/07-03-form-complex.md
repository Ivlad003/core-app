# 07-03 Form complex (array/object/oneOf/anyOf/allOf)

> **Status:** ⬜ todo
> **Spec:** §4.5 array/object/oneOf, G-P15 branch-switch
> **Estimated effort:** 4 hours
> **Depends on:** [07-02 Form primitives](07-02-form-primitives.md)
> **Blocks:** [07-04 Form binary + JSON-fallback](07-04-form-binary.md)

## Why
Polymorphic schemas appear in >50% of real APIs. Without proper oneOf handling the user won't be able to call the endpoint.

## Acceptance criteria
- [ ] **array**:
  - Primitive items → tag-input (chip-style entry).
  - Object items → repeater with a `+` button; each item — collapsible group.
  - `minItems` / `maxItems` validation.
- [ ] **object**:
  - Nested `Form` (vertical), depth-limited to 5; beyond that — JSON-editor fallback.
  - `additionalProperties: true` → key-value editor at the bottom.
- [ ] **oneOf / anyOf**:
  - Picker for variant selection (using `discriminator` if present; otherwise — by the title field of each variant).
  - On variant change → **form state cleared** for the previous branch (G-P15).
  - `NSAlert` warning if there is unsaved input in the previous branch: "Changing the type will discard the previous variant's data" / Cancel.
- [ ] **allOf**: merged fieldset of all schemas (union of properties).
- [ ] **$ref**: resolved from the parent schema; recursion depth 3, then fallback to JSON-editor.
- [ ] **Fallback to JSON-editor**: for recursion >3 OR for unrecognized type combinations. Editor — Monaco-style with highlighting, validate on blur.

## Implementation notes
- Recursive view (`AnyFormFieldRenderer`) with a depth-counter in the environment.
- Discriminator handling: for OpenAPI 3.0 — `discriminator.propertyName` + `mapping`.
- JSON-editor fallback: can use a `CodeEditor` Swift package or a simple `TextEditor` + syntax highlight.

## Tests required
- [ ] Unit: oneOf branch switch — previous fields removed from form state.
- [ ] Unit: array repeater min/max enforced.
- [ ] Snapshot: complex schema (Stripe Charge `metadata` + `payment_method_data` oneOf) renders.

## Definition of done
- [ ] All AC passed
- [ ] Visual regression test for oneOf with 3 variants

---

← Previous: [07-02 Form primitives](07-02-form-primitives.md) | ↑ [Index](../README.md) | Next: [07-04 Form binary + JSON-fallback →](07-04-form-binary.md)
