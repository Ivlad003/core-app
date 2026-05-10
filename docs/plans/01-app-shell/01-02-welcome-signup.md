# 01-02 Welcome window + signup

> **Status:** ✅ done
> **Spec:** §4.7, §4.7+
> **Estimated effort:** 3–4 hours
> **Depends on:** [01-01 App lifecycle](01-01-app-lifecycle.md)
> **Blocks:** [01-03 Passcode + Touch ID](01-03-passcode-touchid.md)

## Why
First-run UX is a critical adoption moment. The user must create a local account without password friction (§4.7).

## Acceptance criteria
- [ ] `WelcomeWindow` shows automatically if a `User` record is missing in SwiftData.
- [ ] 3-card layout: "Create your first project" / "Import backup (v1.1)" / "Explore example".
- [ ] "Import" card — disabled with tooltip "Available in v1.1" (because §4.10 full bundle is post-MVP).
- [ ] "Example" card — bootstraps the Petstore OpenAPI Source (optional in this phase, can be a TODO shim).
- [ ] Inline form: `displayName` (required, ≥1 character), `email` (optional).
- [ ] Toggle "Crash reports opt-in" — **OFF by default** (G-P20).
- [ ] "Get started" button (primary, `Return`) is enabled as soon as `displayName` is valid.
- [ ] Saves `User` to SwiftData with `keychainAccountRef = UUID()`. Writes account meta info to the Keychain (via `KeychainService`).
- [ ] After successful signup closes Welcome and opens MainWindow with NewProjectSheet.

## Implementation notes
- Don't block submit while the user types — debounce 200ms (G-P16).
- VoiceOver labels on all controls (research macOS A11y).
- `email` — don't validate the format strictly; it's optional.

## Tests required
- [ ] UI test: on a clean Mac → Welcome → fill name → Get started → MainWindow.
- [ ] Snapshot test: Welcome empty / partly filled / valid.
- [ ] Unit: signup creates a `User` + Keychain ref.

## Definition of done
- [ ] All AC passed
- [ ] Welcome doesn't show after a successful signup on the next launch

---

← Previous: [01-01 App lifecycle](01-01-app-lifecycle.md) | ↑ [Index](../README.md) | Next: [01-03 Passcode + Touch ID →](01-03-passcode-touchid.md)
