# 01-01 App lifecycle + main window

> **Status:** ✅ done
> **Spec:** §6, §1.1, §4.5 (dashboard shell)
> **Estimated effort:** 3–4 hours
> **Depends on:** [00-05 CI / lint](../00-foundations/00-05-ci-lint.md)
> **Blocks:** [01-02 Welcome + signup](01-02-welcome-signup.md)

## Why
Before writing features, you need the `App`, `Scene`, `MainWindow` structure that the rest of the SwiftUI views attach to.

## Acceptance criteria
- [ ] `CoreApp.swift` — `@main App` with `WindowGroup`s:
  - `MainWindow` (id: `main`) — primary dashboard window
  - `WelcomeWindow` (id: `welcome`) — for §01-02
  - `SettingsScene` (`Settings { ... }`) — for §01-04
- [ ] `MainWindow` has a `NavigationSplitView`: sidebar (Sources, Dashboards), content (active dashboard).
- [ ] Empty state in MainWindow: "Create your first project" CTA → opens NewProjectSheet.
- [ ] Title bar: project name + edited indicator (•).
- [ ] Menu (`Commands`): File / Edit / View / Window / Help — stubs for now with ⌘N, ⌘O, ⌘S, ⌘Q.
- [ ] Window resize-frame: min 1024×640, default 1280×800; persistence via `SceneStorage`.
- [ ] `onOpenURL` hook on the root App for future Universal Links / custom-scheme (05-03).

## Implementation notes
- macOS-only target → don't write a UIKit shim, only AppKit/SwiftUI hybrids where needed (`NSWindow` for sheet customization in Welcome).
- `@Environment(\.modelContext)` — propagate down from App; don't create a second `ModelContainer`.
- Don't optimize scroll perf here — that's the job of 07-01 lazy-mount.

## Tests required
- [ ] UI test: app launches, MainWindow visible, can be closed via ⌘Q.
- [ ] Snapshot test: empty state.
- [ ] Manual: title bar shows `• {name}` when there are unsaved changes (will work after 12-01).

## Definition of done
- [ ] All AC passed
- [ ] App launches on macOS 14 and 15

---

← Previous: [00-05 CI / lint](../00-foundations/00-05-ci-lint.md) | ↑ [Index](../README.md) | Next: [01-02 Welcome + signup →](01-02-welcome-signup.md)
