# 00-01 Project setup

> **Status:** ⬜ todo
> **Spec:** §6, §7 of [main.spec.md](../../../main.spec.md)
> **Estimated effort:** 3–4 hours
> **Depends on:** — (entry point)
> **Blocks:** [00-02 SwiftData base](00-02-swiftdata-versioned.md)

## Why
Everything else depends on a clean Xcode project with pinned dependency versions, target platform macOS 14+, and configured build schemes.

## Acceptance criteria
- [ ] Xcode workspace `CORE.xcworkspace` created with targets: `CORE` (.app), `CORECore` (Swift Package), `CORETests`, `COREUITests`.
- [ ] Deployment target: **macOS 14.0**.
- [ ] Swift version: **5.10** (ready for Swift 6 strict concurrency).
- [ ] Dependencies via SPM:
  - `swift-openapi-generator` (latest stable)
  - `SwiftSoup` (for §4.2)
  - `Sparkle` 2.x (for §14-02 — add now)
  - `swift-collections`, `swift-async-algorithms`
- [ ] `project.yml` (XcodeGen) — project generation reproducible from YAML, not from .xcodeproj in git.
- [ ] Bundle ID: `com.core.app`.
- [ ] App icon placeholder (1024×1024 + all sizes).
- [ ] `Info.plist`: `LSMinimumSystemVersion = 14.0`, `NSAppleEventsUsageDescription`, `CFBundleURLTypes` (empty stub for §05-03).

## Implementation notes
- XcodeGen enables reproducible setup; the alternative — Tuist, but with more boilerplate.
- Don't commit `.xcodeproj`/`.xcworkspace` — they are generated from `project.yml`.
- Swift 6 mode in MVP — `-strict-concurrency=targeted` (not `complete`); raise to `complete` once the actor architecture in §4.6 stabilizes.
- Add the Sparkle SDK now even if you'll integrate it in §14-02 — it registers EdDSA helper bins during `swift package resolve`.

## Tests required
- [ ] `xcodebuild build -scheme CORE -destination 'platform=macOS'` green.
- [ ] `swift test` for `CORECore` (placeholder test passes).
- [ ] CI workflow stub runs both.

## Definition of done
- [ ] All AC passed
- [ ] README at the repo root contains the `./scripts/bootstrap.sh` instruction (XcodeGen + SPM resolve)
- [ ] `git status` clean after `xcodegen generate` (generated files in `.gitignore`)

---

← Previous: — | ↑ [Index](../README.md) | Next: [00-02 SwiftData base →](00-02-swiftdata-versioned.md)
