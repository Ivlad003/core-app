# 00-05 CI / lint setup

> **Status:** ✅ done
> **Spec:** §7 (Observability)
> **Estimated effort:** 3 hours
> **Depends on:** [00-04 Keychain wrapper](00-04-keychain-wrapper.md)
> **Blocks:** [01-01 App lifecycle](../01-app-shell/01-01-app-lifecycle.md)

## Why
Without CI, the first feature PRs will break the build and the code will drift to inconsistent style. Better to install the enforcement layer now while the codebase is small.

## Acceptance criteria
- [ ] **GitHub Actions** workflow `.github/workflows/ci.yml` with jobs:
  - `build` — `xcodebuild build -scheme CORE -destination 'platform=macOS'`
  - `test` — `xcodebuild test -scheme CORETests`
  - `lint` — `swiftlint lint --strict`
  - `format-check` — `swift-format lint -r .` (strict mode)
- [ ] **SwiftLint** config `.swiftlint.yml` with custom rules:
  - `no_print` — bans `print()` outside tests
  - `no_direct_secitem` — bans direct SecItem API calls
  - `no_force_unwrap` (warning, not error)
  - `force_https` — bans `http://` in source
  - line_length: 140
- [ ] **swift-format** with team style (4 spaces, no semicolons).
- [ ] **pre-commit hook** via `lefthook` or `pre-commit.com`: runs format-check + lint on staged Swift files.
- [ ] CI green on pull requests and on push to `main`.

## Implementation notes
- macOS runners on GitHub Actions — `macos-14` for the macOS 14 SDK; the 6-hour-per-job quota is plenty for CORE.
- Caching: `~/Library/Developer/Xcode/DerivedData` via `actions/cache@v4`, key — hash of `Package.resolved`.
- SwiftLint custom rules — regex-based, simple YAML format.
- For PRs from contributors without MAS — auto-skip the `notarize` job (will be added in 14-02).

## Tests required
- [ ] CI workflow runs and passes on a fresh PR.
- [ ] An intentional lint violation (e.g., `print(...)`) breaks the `lint` job.
- [ ] Pre-commit hook blocks a commit with a formatter violation.

## Definition of done
- [ ] All AC passed
- [ ] CI badge in `README.md` of the repo
- [ ] `docs/dev-guide.md` updated with pre-commit setup instructions

---

← Previous: [00-04 Keychain wrapper](00-04-keychain-wrapper.md) | ↑ [Index](../README.md) | Next: [01-01 App lifecycle →](../01-app-shell/01-01-app-lifecycle.md)
