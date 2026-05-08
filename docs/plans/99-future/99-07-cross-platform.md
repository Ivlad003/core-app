# 99-07 Cross-platform (v2.0)

> **Status:** ⬜ todo (v2.0)
> **Spec:** §9 v2.0 cross-platform
> **Estimated effort:** 30+ hours (major rewrite)
> **Depends on:** [99-06 AI Agent Layer preview](99-06-ai-agent.md)
> **Blocks:** [99-08 Action chaining DAG](99-08-chaining-dag.md)

## Why
Windows/Linux users have been waiting since MVP launch. Decision-point: keep Swift-native + a cross-platform stack (Tauri shell) or rewrite cross-platform-native (Tauri + TypeScript).

## Acceptance criteria
- [ ] **Decision document** `docs/cross-platform-strategy.md`:
  - **Option A**: Tauri shell + reuse Swift core via swift-cross-platform — hard, Swift on Linux is still maturing.
  - **Option B**: Tauri + TypeScript full rewrite — more familiar, but loses native macOS feel.
  - **Option C**: SwiftUI 6+ multi-platform (Linux SwiftUI WIP via Skip) — high risk.
  - Recommendation: **Option B** with shared schema files (.json) as the contract between macOS-native and Tauri builds.
- [ ] **Shared formats**: `.corebundle`, OpenAPI specs, Markdown export — identical between macOS and cross-platform builds.
- [ ] **Platform-specific limitations**:
  - Linux: no Apple Keychain → fallback to `libsecret` or a passphrase-encrypted file vault.
  - Windows: no Keychain access groups → use Windows Credential Manager.
- [ ] **Distribution**:
  - Windows: signed `.msi` + auto-update via Squirrel.Windows.
  - Linux: AppImage / flatpak / snap.
- [ ] **CI matrix**: macOS + Windows + Linux runners on GitHub Actions.

## Implementation notes
- Don't start without a firm market signal — a solo-dev pet project can't be spread thin.
- If accepted — separate repo `core-cross` with shared submodule.
- First 6 months of MVP — focus on macOS, then re-evaluate.

## Tests required
- [ ] CI green on all 3 platforms.
- [ ] `.corebundle` round-trip: export from macOS → import on Linux → identical state.

## Definition of done
- [ ] All AC passed
- [ ] Public release on Windows + Linux

---

← Previous: [99-06 AI Agent Layer preview](99-06-ai-agent.md) | ↑ [Index](../README.md) | Next: [99-08 Action chaining DAG →](99-08-chaining-dag.md)
