# 01-04 Settings shell

> **Status:** ✅ done
> **Spec:** §4.7 (Privacy & Security), §4.9+ (AI), §4.6+ (Storage), §5 (Updates)
> **Estimated effort:** 3 hours
> **Depends on:** [01-03 Passcode + Touch ID](01-03-passcode-touchid.md)
> **Blocks:** [02-01 Provider abstraction](../02-ai-providers/02-01-provider-abstraction.md)

## Why
Settings is a separate Scene with tabs. Each subsequent phase will add its own tab — the framework needs to be in place now.

## Acceptance criteria
- [ ] `SettingsScene` with `TabView` styled `.tabViewStyle(.automatic)` (macOS native).
- [ ] Tabs (in order): General, AI, Privacy & Security, Storage, Updates, Network.
- [ ] Each tab — a separate SwiftUI View, injected via `@Environment(...)` (no global singletons).
- [ ] **General**: app theme (system/light/dark), auto-save debounce (shows current — read-only in MVP).
- [ ] **Privacy & Security**: passcode/Touch ID toggle (integrated with 01-03 `AppLockService`); anonymous crash reports toggle.
- [ ] **Storage**: section showing the SwiftData store size, snapshots dir. "Reveal in Finder" button. Retention items for audit (will be added in 09-02).
- [ ] **Updates**: channel (stable/beta), check frequency, "Check now" button (integrated with Sparkle in 14-02 — stub for now).
- [ ] **Network**: User-Agent (for §4.13), proxy override (optional, not in MVP).
- [ ] Settings closes via ⌘W; field state persists to SwiftData / `UserDefaults` (per-toggle decision).

## Implementation notes
- `SettingsLink` from SwiftUI macOS 14+ — "Open Settings…" button in the App menu.
- Keep tabs in separate `Settings*.swift` files so future PRs don't touch a single monolith.
- Track changes via `@AppStorage` for boolean toggles, `@Bindable` for AISettings (will be in 02-01).

## Tests required
- [ ] UI test: open Settings (`⌘,`), switch tabs, return — state preserved.
- [ ] Snapshot test for each tab's empty state.

## Definition of done
- [ ] All AC passed
- [ ] Settings opens from MainWindow and Welcome

---

← Previous: [01-03 Passcode + Touch ID](01-03-passcode-touchid.md) | ↑ [Index](../README.md) | Next: [02-01 Provider abstraction →](../02-ai-providers/02-01-provider-abstraction.md)
