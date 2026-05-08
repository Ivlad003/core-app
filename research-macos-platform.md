# Research: macOS-specific distribution and persistence risks for CORE

> Goal: `main.spec.md` v0.3. Focus — how §5 (NFR), §6 (architecture), §7 (stack), §8 (data model) will survive prod on macOS 14+. Nothing is fabricated.

---

## 1. Code Signing + Notarization (Developer ID + `notarytool`)

**1.1 Hardened runtime not enabled → reject.** Without `--options runtime`, notarytool returns `executable does not have the hardened runtime enabled` ([Godot #83469](https://github.com/godotengine/godot/issues/83469), [Apple forum 117816](https://developer.apple.com/forums/thread/117816)). **CORE:** §5 mentions notarization, but the build flag is not pinned. **Not covered.**

**1.2 Wrong certificate.** A frequent cause — `Apple Development` instead of `Developer ID Application` ([Apple — Resolving common notarization issues](https://developer.apple.com/documentation/security/resolving-common-notarization-issues)). **CORE:** §5/§7 do not specify the type. **Not covered.**

**1.3 Sequoia removed the Control-click bypass.** macOS 15: right-click "Open" no longer bypasses Gatekeeper ([Tsai 2024-07](https://mjtsai.com/blog/2024/07/05/sequoia-removes-gatekeeper-contextual-menu-override/), [iDownloadBlog 2024-08](https://www.idownloadblog.com/2024/08/07/apple-macos-sequoia-gatekeeper-change-install-unsigned-apps-mac/)). One non-notarized build = mass churn. **CORE:** §2.1 first-run will break before welcome. **Not covered.**

**1.4 Stapler ticket for offline verification.** Without `xcrun stapler staple`, Gatekeeper fails offline ([frr.dev Notarization Guide](https://www.frr.dev/posts/macos-notarization-guide-linter/)). **CORE:** §5 mentions only notarytool. **Not covered.**

**1.5 JIT entitlement for local ML.** While Ollama is a separate HTTP process, the risk is dormant. With FoundationModels integration, `com.apple.security.cs.allow-jit` will be required ([Apple forum 660123](https://developer.apple.com/forums/thread/660123)). **CORE:** §4.9 — Ollama is external. **Implicitly covered.**

**1.6 Sparkle XPC signature.** The helper has the `-spks` suffix with its own entitlements; otherwise cryptic XPC errors ([Steinberger — Sparkle and Tears](https://steipete.me/posts/2025/code-signing-and-notarization-sparkle-and-tears)). **CORE:** §7 does not mention Sparkle. **Not covered.**

---

## 2. MAS sandbox vs Developer ID — trade-offs

**2.1 Keychain access group in sandbox.** App Sandbox does not block access groups, but the provisioning profile must whitelist the string; otherwise — `errSecMissingEntitlement` (-34018) ([KeychainAccess #52](https://github.com/kishikawakatsumi/KeychainAccess/issues/52), [Apple — Keychain Access Groups](https://developer.apple.com/documentation/bundleresources/entitlements/keychain-access-groups)). Hardcoded TEAM_ID = team change = loss of keychain. **CORE:** §4.3 fixes the prefix without a migration plan. **Not covered.**

**2.2 Custom URL scheme `core://oauth/...`.** Works in both modes. ASWebAuthenticationSession is sandbox-friendly ([Apple — Configuring App Sandbox](https://developer.apple.com/documentation/xcode/configuring-the-macos-app-sandbox)). **CORE:** §4.3 — **covered.**

**2.3 Network client entitlement.** Without `com.apple.security.network.client`, URLSession returns `Operation not permitted` ([Medium — Entitlements Guide](https://medium.com/@info_4533/macos-app-entitlements-guide-b563287c07e1)). **CORE:** §7 does not mention it. **Not explicitly covered.**

**2.4 NSSavePanel/NSOpenPanel in sandbox.** Grants only one-shot access; repeated writes to the same folder require a security-scoped bookmark ([appcoda — User Intent](https://www.appcoda.com/mac-apps-user-intent/), [delasign — Persist File Access](https://www.delasign.com/blog/how-to-persist-file-access-on-macos-using-swift-and-scoped-url-bookmarks/)). **CORE:** §4.14.2+ writes `runs/<id>-<timestamp>.ndjson` repeatedly — in a MAS build it will fail. **Not covered.**

**2.5 CVE-2025-31191.** Microsoft 2025 found a bookmark sandbox escape; Apple patched it, review tightened ([MS Security](https://www.microsoft.com/en-us/security/blog/2025/05/01/analyzing-cve-2025-31191-a-macos-security-scoped-bookmarks-based-sandbox-escape/)). **CORE:** Not covered — macOS 15.4+ baseline is required for any bookmark code.

**2.6 Conclusion.** Developer ID is simpler: NSSavePanel without bookmark, no temporary-exception. §4.10 v1.1 `.corebundle` (Argon2id + atomic ops in `~/Library/Application Support/`) will likely require temporary-exception entitlements that review takes a long time on ([Apple — App Sandbox Info](https://developer.apple.com/help/app-store-connect/reference/app-sandbox-information/)). **CORE:** §5 "optional MAS" — realistically **defer to v1.2+.**

---

## 3. SwiftData in production

**3.1 Migration crashes.** "Crashes millions of apps" ([dev.to WWDC 2025](https://dev.to/arshtechpro/wwdc-2025-swiftdata-ios-26-class-inheritance-migration-issues-30bh)). Transformable properties must be optional, otherwise lightweight migration fails ([Apple forum 758874](https://developer.apple.com/forums/thread/758874)). **CORE:** §8 contains several `Data` JSON blobs (`parsedPayload`, `requestSchema`, `position`) — every format change breaks the schema without `VersionedSchema`. §10 risk #10 — only about bundle migration. **Not covered.**

**3.2 Large datasets (>10k entities).** Migration can take minutes; user killing the app ⇒ corrupted store ([JacobsTechTavern](https://blog.jacobstechtavern.com/p/high-performance-swiftdata)). **CORE:** §5 NFR does not limit entities/Project. Postman collection of 5k × re-ingest = 50k+ Actions. **Not covered.**

**3.3 ModelContext is not Sendable.** ModelActor weird; main+model actor concurrently hit the store ([Massicotte — ModelActor](https://www.massicotte.org/model-actor/), [Apple forum 805409](https://developer.apple.com/forums/thread/805409), [Fatbobman](https://fatbobman.com/en/posts/concurret-programming-in-swiftdata/)). **CORE:** §6 — several actors write metadata (last_used_at, isOrphan). The "PersistentIdentifier between actors" pattern is not pinned. **Not covered.**

**3.4 Silent auto-save failures.** SwiftData iOS 18+ swallows save without error ([distantjob](https://distantjob.com/blog/core-data-vs-swiftdata/)). **CORE:** §4.10 debounce 500ms has a toolbar indicator "Save failed" — **partially covered**, without fault-injection tests.

**3.5 SwiftData slower than Core Data 2025.** [hashstudioz](https://www.hashstudioz.com/blog/swiftdata-vs-core-data-which-should-you-choose-in-2025/), [cocoacasts](https://cocoacasts.com/why-i-chose-core-data-over-swift-data-for-hive-notes). **CORE:** §5 "parsing 200 endpoints < 3s" — without batch insert it will not fit. **Not covered.**

**3.6 iCloud-sync corruption.** Concurrent migration on two devices loses data. **CORE:** §4.10 deliberately without `NSPersistentCloudKitContainer`. **Covered.**

---

## 4. Apple Keychain — real pitfalls

**4.1 ThisDeviceOnly blocks Time Machine restore.** Local Items keychain is encrypted with a key bound to the physical machine; even with the user password, TM-restore does not decrypt ([HN 24626562](https://news.ycombinator.com/item?id=24626562), [JustAnswer](https://www.justanswer.com/mac-computers/bosy9-need-restore-key-chain-time-machine-backup.html)). **CORE:** §4.10 acknowledges ("not portable"), but after TM the user will see "Reauthorize" without explanation. **Covered with a gap** — a post-restore screen is needed.

**4.2 Changing TEAM_ID = loss of keychain.** Resigning with a different team changes the access group, all secrets become inaccessible ([Apple forum 698931](https://developer.apple.com/forums/thread/698931), [QA1726](https://developer.apple.com/library/archive/qa/qa1726/_index.html)). **CORE:** §4.3 hardcodes the prefix. **Not covered.**

**4.3 `errSecItemNotFound` vs `errSecMissingEntitlement`.** The first is normal; the second is critical (entitlement broken) ([Flutter #132997](https://github.com/flutter/flutter/issues/132997), [KeychainAccess #52](https://github.com/kishikawakatsumi/KeychainAccess/issues/52)). **CORE:** §4.11.7 catches only NotFound. **Partially covered.**

**4.4 Login-keychain password mismatch.** Changing the macOS password outside the system UI blocks the login keychain ([Apple Support kyca1243](https://support.apple.com/guide/keychain-access/if-youre-asked-for-access-to-your-keychain-kyca1243/mac)). **CORE:** Generic password in the access group does not depend on the login keychain. **Covered.**

**4.5 Reset Keychains wipes all CORE secrets.** The user resets — Keychain is empty, SwiftData `Credential` rows remain orphan refs. **CORE:** §4.11.7 cleanup on delete; the reverse case (keychain gone, SwiftData alive) self-heal is not described. **Not covered.**

---

## 5. Auto-update / Sparkle

**5.1 Sparkle 2 EdDSA standard 2025.** DSA deprecated, key via `./bin/generate_keys`, public key base64 in Info.plist ([Sparkle EdDSA migration](https://sparkle-project.org/documentation/eddsa-migration/), [docs](https://sparkle-project.org/documentation/)). **CORE:** §7 does not mention Sparkle — without it, Developer ID users will get stuck on v0.1. **Not covered.**

**5.2 Storing the private key.** Sparkle: key not on the appcast server ([publishing](https://sparkle-project.org/documentation/publishing/)). **CORE:** infra concern, not covered.

**5.3 Sandboxed Sparkle XPC bundle IDs.** InstallerLauncher has the `-spks` suffix, otherwise XPC errors ([Steinberger](https://steipete.me/posts/2025/code-signing-and-notarization-sparkle-and-tears)). **CORE:** While Developer ID — passive risk; sandbox-on = breakage. **Not covered.**

**5.4 MAS vs self-host update split.** In MAS, Apple updates, without Sparkle ([Sparkle GitHub](https://github.com/sparkle-project/Sparkle)). **CORE:** §5 "optional MAS" = conditional compilation of two builds. **Not covered.**

**5.5 `generate_appcast` auto-signs delta updates.** ([publishing](https://sparkle-project.org/documentation/publishing/)). **CORE:** Not described.

---

## 6. Crash reporting and telemetry without privacy compromise

**6.1 Sentry MAS = native crashes off.** "MAS sandbox restrictions disable native crash handling" ([Sentry troubleshooting](https://docs.sentry.io/platforms/apple/guides/macos/troubleshooting/)). **CORE:** §5 "Crashlytics (opt.)" — in a MAS build it will silently disappear. **Not covered.**

**6.2 NSException is not caught without explicit opt-in.** Requires `enableUncaughtNSExceptionReporting = true` ([Sentry docs](https://docs.sentry.io/platforms/apple/guides/macos/)). **Not covered.**

**6.3 PLCrashReporter opt-in pattern.** [PLCrashReporter](https://github.com/microsoft/plcrashreporter) provides `hasPendingCrashReport()` — show dialog → upload. **CORE:** §4.7 privacy-first, but §5 crash-opt-in is not defined. **Not covered.**

**6.4 OSLog `<private>` leaks.** Strings are masked, but not int/bool ([SwiftLee](https://www.avanderlee.com/debugging/oslog-unified-logging/), [Apple OSLogPrivacy](https://developer.apple.com/documentation/os/oslogprivacy)). Xcode dev-build disables redaction — leak in development is invisible ([Steinberger 2025](https://steipete.me/posts/2025/logging-privacy-shenanigans), [Tsai](https://mjtsai.com/blog/2025/08/04/logging-privacy-shenanigans/)). **CORE:** §4.3 mask `••••<last4>` — good; integer statusCode/bytes can potentially leak. **Partially covered.**

**6.5 Minidumps contain passwords.** Include env vars, in-memory data ([Sentry](https://docs.sentry.io/platforms/apple/guides/macos/troubleshooting/)). A crash on OAuth callback can capture refresh_token in the dump before server-side stripping. **CORE:** Not covered.

**6.6 Opt-in dialog before `startCrashHandler()`.** ([sentry-cocoa #156](https://github.com/getsentry/sentry-cocoa/issues/156)). **CORE:** §4.7 Welcome without consent screen. **Not covered.**

---

## Top-5 distribution risks for CORE MVP launch

1. **Time Machine + ThisDeviceOnly = silent UX collapse.** §4.10 acknowledges that migration is not portable, but after TM-restore the user will see "Reauthorize" without explanation. A post-restore screen is needed.
2. **SwiftData without `VersionedSchema` + 50k+ Actions.** §8 has no version stamp; the very first `@Model` change breaks snapshot.sqlite from §4.10 P0. On Intel SSDs, lightweight migration may fail mid-way. §8.1 "SwiftData schema versioning" is needed.
3. **Sparkle missing in §7.** Without it, Developer ID users will be stuck on v0.1. Sparkle 2 + EdDSA + sandboxed XPC helper = ~a week, not planned in §9 Roadmap MVP.
4. **Hardcoded `<TEAM_ID>.com.core.shared`.** Any change of the Apple Developer Program owner = loss of all credentials without a migration flow. §4.3 has no secondary access group for the transition period.
5. **NSSavePanel without security-scoped bookmarks (§4.14.2+ CSV runs).** Developer ID is OK; any sandbox-on/MAS — repeated writes will fail. All file I/O must be wrapped in a bookmark helper now.

---

> All sources are cited inline — the consolidated list is not duplicated. Key domains: developer.apple.com (forums, docs), sparkle-project.org, docs.sentry.io, github.com/microsoft/plcrashreporter, steipete.me, mjtsai.com, massicotte.org, fatbobman.com, blog.jacobstechtavern.com, microsoft.com/security, support.apple.com.
