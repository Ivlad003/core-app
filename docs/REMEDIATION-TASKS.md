# CORE — Remediation Tasks (post code-review 2026-05-10)

> **Source:** code review against `main.spec.md` v0.3 on branch `minimax-m2.5_test`.
> **Why this exists:** the dashboard in `docs/plans/README.md` claims **62/66 done**, but six full phases (03 / 09 / 11 / 12 / 13 / 14) have **zero implementation** and several "done" items violate the spec. This document is the punch-list to bring the codebase in line with what is actually claimed.
> **Format:** every task is independently actionable — owner / effort / files touched / acceptance criteria / verification.
> **Estimated total effort:** ~32–40 engineer-days for P0+P1; ~50–60 days for full MVP closure.

---

## Legend

| Mark | Meaning |
|---|---|
| 🔴 **P0** | Blocks any further merge. Security or "claimed-done feature is missing". |
| 🟠 **P1** | Required for honest MVP. |
| 🟡 **P2** | Quality, polish, perf. |
| 🧪 | Verification step (test or manual smoke). |
| 📎 | Spec anchor (§X.Y in `main.spec.md`). |

---

## P0 — Critical, do these first (5 tasks · ~7–9 days)

### P0-01 Move all credential secrets out of SwiftData into Keychain

> 📎 §4.3 · §8 ("Credentials are stored EXCLUSIVELY in Keychain")
> ⏱ ~1.5 day · Owner: TBD · Status: ⬜

**Problem:** `Credential` model in `CORECore/Sources/Models/Models.swift:204–328` persists `apiKey`, `password`, `bearerToken`, `customHeadersData`, `oauthConfigData` as plaintext SwiftData columns. `CredentialAttacher.swift:97–141` reads them directly, never touching Keychain.

**Acceptance:**
- [ ] Remove fields `apiKey`, `password`, `bearerToken`, `customHeadersData`, `oauthConfigData` from `Credential`.
- [ ] Add a `SchemaV2` migration that strips these columns; ship a one-shot migrator that re-prompts the user for re-entry (no silent loss).
- [ ] `CredentialAttacher.attach(...)` reads `credential.keychainRef` → `KeychainService.load(ref:)` → injects header / query / Bearer.
- [ ] `CustomHeader` map encrypted as a single Keychain blob keyed by the credential UUID.
- [ ] Audit log entry on every read (no payload, just `credentialId`).

**🧪 Verify:**
- New test `CredentialAttacherTests.swift`: no plaintext value reachable through the model after save.
- `sqlite3 store.sqlite '.schema Credential'` → no token-shaped columns.

---

### P0-02 Fix OAuth `state` and `code_verifier` validation against Keychain

> 📎 §4.3 ("`state` is present and matches the one CORE stored in **Keychain**", "a `code_verifier` for that `state` exists in **Keychain**")
> ⏱ ~1 day · Status: ⬜

**Problem:** `CORECore/Sources/Auth/OAuthFlow.swift:144–168` validates `returnedState == state` using the in-process local variable. The persisted `PendingAuthorization` is never read back. `cleanupPendingAuthorization` stashes the Keychain UUID in `UserDefaults` — a non-secure store and racy on crash.

**Acceptance:**
- [ ] Drop the `UserDefaults` indirection. Store `PendingAuthorization` under a deterministic Keychain account `oauth_pending_<sourceId>` (no extra UUID lookup).
- [ ] On callback: load `PendingAuthorization` from Keychain → assert `loaded.state == returnedState` AND `loaded.codeVerifier != nil`. Otherwise → `OAuthError.stateMismatch` + audit entry + alert "⚠ Suspected authorization interception".
- [ ] On any failure path (mismatch / `invalid_grant` / user cancel) — `SecItemDelete` for every partial entry from the session.
- [ ] Add `expiresAt` (10-minute window) to `PendingAuthorization`; reject expired callbacks.

**🧪 Verify:**
- Unit test: feeding an attacker-controlled `state` query param without prior Keychain entry → `OAuthError.stateMismatch`.
- Unit test: tampered `state` after legitimate `authorize()` → throws + Keychain cleaned.

---

### P0-03 Reconcile redirect URI scheme and wire the callback router

> 📎 §4.3 (Universal Links primary, `core://oauth/callback/<source-id>` fallback)
> ⏱ ~1 day · Status: ⬜

**Problem:** three different scheme strings disagree:
- `OAuthFlow.swift:68,76` → `core://oauth/callback`
- `Info.plist:34` → `core-api`
- `CoreApp.swift:29` → `if url.scheme == "core-api"`

The `OAuthCallbackRouter` (already present, 364 lines) is never subscribed to incoming URLs.

**Acceptance:**
- [ ] Pick one scheme: `core` (matches the spec). Update Info.plist `CFBundleURLSchemes` array, redirect URIs in `OAuthProviderConfig`, the `application(_:open:)` handler.
- [ ] Append `<source-id>` to redirect URI: `core://oauth/callback/<source-id>` so the router can dispatch.
- [ ] In `CoreAppDelegate.handleIncomingURL`, route directly to `OAuthCallbackRouter.shared.handle(url:)` (await via `Task`); remove the orphan `Notification.Name.handleOAuthCallback` indirection or actually subscribe somebody to it.
- [ ] Defer Universal Links to a follow-up task (P2-01) but leave the router code path that already supports them.

**🧪 Verify:**
- Manual: launch flow, complete an OAuth round-trip against a public test IdP (e.g. Google, GitHub with a stub client_id), verify token lands in Keychain.
- Add `OAuthCallbackRouterTests` with a synthetic callback URL.

---

### P0-04 Fix `KeychainService` access-group placeholder bug

> 📎 §4.3 / §5 ("access group `<TEAM_ID>.com.core.shared`")
> ⏱ ~0.5 day · Status: ⬜

**Problem:** `KeychainService.swift:181`:
```swift
if accessGroup != "$(AppIdentifierPrefix)com.core.shared" {
    query[kSecAttrAccessGroup] = accessGroup
}
```
Compares the literal placeholder string to itself — the branch **never executes**, so `kSecAttrAccessGroup` is never added. Items end up scoped to the bundle ID alone, breaking shared-keychain reads.

Bonus: entitlements file declares `$(AppIdentifierPrefix)com.core.app`, not `<TEAM_ID>.com.core.shared` per spec.

**Acceptance:**
- [ ] Define `KeychainService.defaultAccessGroup` from a build setting (`KEYCHAIN_ACCESS_GROUP`) injected at compile time, not a string template.
- [ ] Update `CORE.entitlements` to `<TEAM_ID>.com.core.shared` (use a build-time placeholder if Team ID isn't yet decided).
- [ ] Always set `kSecAttrAccessGroup` on every `SecItemAdd` / `SecItemCopyMatching` / `SecItemUpdate` / `SecItemDelete`.
- [ ] Fix `KeychainService.deleteAll(...)` return value — currently always returns `1` (line 367).
- [ ] Replace `KeychainService.load(account:)` overload that fabricates a fresh `KeychainItemRef` UUID — confusing API; either drop it or document explicitly.

**🧪 Verify:**
- Reuse an existing `KeychainServiceTests` test, add asserts on `kSecAttrAccessGroup` presence by reading the resulting query dictionary.

---

### P0-05 Make the dashboard tell the truth

> ⏱ ~0.5 day · Status: ⬜

**Problem:** `docs/plans/README.md:299–315` shows 62/66 done. `README.md:11–16` shows 4/5 in Phase 00. Six phases (03/09/11/12/13/14) have zero source files but are marked ✅. This rots trust in any future status update.

**Acceptance:**
- [ ] Set Status to `⬜ todo` in every task file under `docs/plans/03-structured-import/03-02-*`, `03-03-*`, `03-04-*`, all of `09-audit/`, all of `11-reingest/`, all of `12-persistence/`, all of `13-test-gen/`, all of `14-distribution/`.
- [ ] Recompute the dashboard in `docs/plans/README.md` to match the real state (foundations done + the partial fronts in 02/04/05/06/07/08).
- [ ] Update top-level `README.md` "Status" section to match.
- [ ] Add `scripts/verify-plan-status.sh` that greps each task file for `Status: ✅ done` and asserts at least one source file mentioned in the task's "Implementation notes" exists. Wire it into CI as a non-blocking check first, blocking after one green run.

**🧪 Verify:**
- `./scripts/verify-plan-status.sh` returns 0 on a clean tree.

---

## P1 — Required for honest MVP (12 tasks · ~25–30 days)

### P1-01 Implement OpenAPI parser (Phase 03-02)

> 📎 §4.1, §4.13 · Spec status today: **claimed done, zero code**
> ⏱ ~3 days · Status: ⬜

**Acceptance:**
- [ ] Add `SwiftOpenAPIGenerator` (or `swift-openapi-runtime` if generator is too heavyweight) to `CORECore` package deps in `project.yml`.
- [ ] New file `CORECore/Sources/Parsing/OpenAPIParser.swift` exposing `func parse(_ data: Data, baseUrl: URL) throws -> ParsedSource`.
- [ ] Internal `$ref` resolution mandatory (spec §4.1).
- [ ] External `$ref` (other file/URL) → emit a `ParseWarning.externalRefRejected` and surface it to the import UI.
- [ ] `(method, path)` dedup: identical operations from multiple `servers` → single `Action` with `serverVariants[]`.
- [ ] Pull `auth` from `components.securitySchemes` into a `DetectedAuthScheme[]`.
- [ ] Errors → typed `OpenAPIParseError` carrying raw error + a "Try again" / "Import as text" recovery hint.

**🧪 Verify:**
- Fixtures: petstore.yaml (3.0), petstore-3.1.yaml, GitHub OpenAPI v3 (≈200 ops). All parse to `Action[]` count matching the operations count after dedup.
- Unit tests for $ref resolution, server-variants dedup, securitySchemes extraction.

---

### P1-02 Implement Postman parser (Phase 03-03)

> 📎 §4.1
> ⏱ ~2 days · Status: ⬜

**Acceptance:**
- [ ] `CORECore/Sources/Parsing/PostmanParser.swift`: handles Collection v2.0 and v2.1.
- [ ] Maps `auth` at collection + request level (precedence: request overrides collection).
- [ ] Imports `environment` as default values (opt-in flag in import UI).
- [ ] Skips `pre-request scripts` and `tests` with a `ParseWarning.postmanScriptIgnored`.
- [ ] Emits a `ParseReport` with counts (imported, skipped, warnings).

**🧪 Verify:**
- Fixtures from Postman docs (basic, OAuth, multiform). Round-trip test: parse → re-export → re-parse → identical Action set.

---

### P1-03 Source-create UI — wire OpenAPI/Postman/text-doc selector

> 📎 §4.1, §4.2, §4.13
> ⏱ ~2 days · Status: ⬜

**Acceptance:**
- [ ] `NewSourceSheet.swift` with three tabs (Structured URL / Structured file / Text doc).
- [ ] Live error surface from P1-01/P1-02 parser warnings.
- [ ] On success → navigate to the action-selection screen (Phase 06).
- [ ] On failure → "Try again" + "Import as text via LLM" buttons (per §4.1).

**🧪 Verify:** E2E manual smoke + 1 UI test for happy path.

---

### P1-04 Real `AuditStore` (Phase 09-01) — per-Project SQLite

> 📎 §4.6+, §6 ("AuditLogger (SQLite per-Project)") · Spec status: **claimed done, just `print(...)`**
> ⏱ ~3 days · Status: ⬜

**Acceptance:**
- [ ] New `CORECore/Sources/Audit/AuditStore.swift` opening `~/Library/Application Support/CORE/audit/<project-id>.sqlite` via `sqlite3` C API or GRDB (decide; GRDB recommended).
- [ ] Schema matches spec §8: `id`, `projectId`, `sourceId?`, `actionId?`, `cardId?`, `eventKind`, `startedAt`, `durationMs`, `statusCode?`, `bytesSent`, `bytesReceived`, `requestId?`, `error?`, `payloadRequest?`, `payloadResponse?`, `caller`.
- [ ] `caller: String` field present from MVP (populated `'user'`) — preserves Phase 99 §4.15 compatibility.
- [ ] Write debounced batch every 200 ms or 50 entries.
- [ ] Replace `Logger.audit(...)` print path with a write to `AuditStore`.

**🧪 Verify:**
- 10k-row insert benchmark < 500 ms.
- Schema fixture matches spec §8 column-by-column.

---

### P1-05 Audit retention + disk-full pause (Phase 09-02)

> 📎 §4.6+ (100 MB / 90 days FIFO)
> ⏱ ~1.5 day · Status: ⬜ · Depends on P1-04

**Acceptance:**
- [ ] `AuditRetentionService` actor: every 1 h check `count > X` AND `min(startedAt) < now - 90d` → FIFO delete.
- [ ] Disk-full handling: catch `SQLITE_FULL`, set in-memory `loggingPaused = true`, surface a banner "Audit log paused — disk full" with "Free up" → opens `Settings → Storage → Audit log management`.
- [ ] Cards continue to execute even when audit is paused.
- [ ] Resume automatically when next write succeeds.

**🧪 Verify:** unit test simulating disk-full via injected error from a wrapper around the SQLite handle.

---

### P1-06 Audit UI — three-pane window with filters + export (Phase 09-03 / 09-04)

> 📎 §4.6+ ("Window → Audit Log, ⇧⌘L")
> ⏱ ~3 days · Status: ⬜ · Depends on P1-04

**Acceptance:**
- [ ] `AuditWindow.swift`, opened by `⇧⌘L`, min size 900×600 pt.
- [ ] Left pane: Source / Action / Status pickers, DatePicker From/To, search, Reset.
- [ ] Center pane: sortable table (time, source, method+path, status, latency); 4xx/5xx in red secondaryLabel; double-click → details.
- [ ] Right pane: Started / Duration / HTTP / Request ID; payload sections only if `Source.logPayloads = true`; on error — Error trace.
- [ ] Footer: "Showing N of M | Used: X MB | Manage retention…".
- [ ] Toolbar Export → NDJSON / CSV → `~/Downloads/`.
- [ ] Debug-nudge inline prompt on `4xx/5xx` when `logPayloads = false`.

**🧪 Verify:** UI test driving filter + export.

---

### P1-07 Auto-save + ⌘S + crash recovery (Phase 12-01 / 12-02)

> 📎 §4.10 P0
> ⏱ ~3 days · Status: ⬜

**Acceptance:**
- [ ] `AutoSaveCoordinator` actor: subscribes to `ModelContext` mutations, debounces 500 ms, calls `try modelContext.transaction { try modelContext.save() }`.
- [ ] `⌘S` and `⇧⌘S` (Save All) wired in `CommandMenu("File")` (currently empty stubs in `CoreApp.swift:106-114`).
- [ ] `SnapshotManager`: on `⌘S`, write a gzipped copy of `store.sqlite` to `~/Library/Application Support/CORE/snapshots/<project-id>/<timestamp>.sqlite.gz` (rolling: 10 latest + 30 daily). **Actually gzip** (currently `MigrationCoordinator` lies — fix it too).
- [ ] Crash recovery: on launch check `UserDefaults.lastCleanShutdownAt`; if missing → sheet "Recover unsaved changes?" with timestamp, Discard / Restore.
- [ ] Toolbar status indicator: Saved / Saved N s ago / Unsaved (orange) / Saving (spinner) / Save failed (red + Retry).
- [ ] `File → Browse Project History…` opens a Time Machine-style picker over snapshots.

**🧪 Verify:** unit test for debounce; manual smoke with forced `kill -9`.

---

### P1-08 Re-ingest pipeline (Phase 11)

> 📎 §4.12 (MVP P0)
> ⏱ ~5 days · Status: ⬜

**Subtasks:**
- **11-01 matching strategy** — `operationId` → `(method, path)` → Levenshtein ≥80% rename suggestion.
- **11-02 transactional apply** — single `modelContext.transaction { … }` for added/removed/changed buckets; rollback on cancel; orphan cards on removed actions.
- **11-03 diff UI sheet** — four-tab `NSPanel.beginSheet` (Added/Removed/Changed/Unchanged) with bulk + sequential review; "Pick replacement…" hook into orphan picker.

**Acceptance:**
- [ ] Manual trigger (`⌘⌥R`) and opt-in 24h auto-trigger per Source.
- [ ] LLM-extracted sources: pre-flight token + dollar estimate via active provider; per-page `contentHash` cache skip.
- [ ] Removed actions → cards transition to `orphan` (do not delete cards automatically).

**🧪 Verify:** integration test: parse a v1 spec → mutate to v1.1 → verify diff buckets land correctly.

---

### P1-09 Orphan cards UX (Phase 10-04 + §4.5+)

> 📎 §4.5+
> ⏱ ~2 days · Status: ⬜

**Acceptance:**
- [ ] `OrphanCardView` modifier: dashed red border, "Action unavailable" badge, dimmed body, disabled Execute.
- [ ] Context menu: "Reassign similar action…" (`⌘R`) ranked by method match → Levenshtein on path → summary; "Mark as deprecated"; "Delete card" (NSAlert .critical).
- [ ] Audit log entries on `orphan_created` / `orphan_rebound` / `orphan_marked_deprecated` / `orphan_deleted` (depends on P1-04).

**🧪 Verify:** unit test for similarity ranking.

---

### P1-10 ExecutionEngine completeness (Phase 08)

> 📎 §4.6
> ⏱ ~3 days · Status: ⬜

**Subtasks:**
- **Streaming (08-03):** replace `session.data(for:)` with `session.bytes(for:)` `AsyncSequence` → push lines via `ExecutionEvent.bodyChunk(.)`. Currently `executeStreaming` literally has a comment "we'll just return the complete response".
- **Binary download (08-04):** for non-text content-type → `URLSession.download(for:)` to a temp file → `NSSavePanel` save-as flow. Detect via `Content-Type` and `Content-Disposition`.
- **Per-source token-bucket rate limit (08-02):** `actor RateLimiter` with `rate=10/s, burst=30` defaults; configurable via `Source.rateLimitOverride`.
- **Cancellation:** wire `Task` storage so `cancel(requestId:)` actually fires (currently `activeRequests` dict is never written to).
- **Error classification:** add Retry-After auto-disable for 429; exponential backoff for 5xx; TLS error red banner with no retry.
- **Bug fix:** `buildURL` (line 316–358) currently spreads every form value into the query string — split path-params, query-params, body-params explicitly using the schema, not the path placeholder check.

**🧪 Verify:** unit tests for SSE chunk delivery, rate-limiter throttling, cancel propagation, query/body split.

---

### P1-11 BudgetTracker actually persists (Phase 02-04 fix)

> 📎 §4.9
> ⏱ ~0.5 day · Status: ⬜

**Acceptance:**
- [ ] `BudgetTracker` accepts an injected `ModelContainer` (drop the "for now in-memory" stub).
- [ ] Aggregate by month for `monthlyBudgetUsd`; expose `BudgetState` stream so UI banner reacts in real time.
- [ ] Hard-stop at 100 %: throw `AIError.budgetExceeded` from any provider call; "Generate" buttons gate via the same state.

**🧪 Verify:** test recording 3 events → reload tracker → totals match.

---

### P1-12 PBKDF2 / passcode policy aligned with spec

> 📎 §4.7 / §4.7+
> ⏱ ~0.5 day · Status: ⬜

**Acceptance:**
- [ ] Allow digit-only passcodes 4–8 chars (spec §4.7) or 6 digits with confirmation (§4.7+). Drop the "letter + digit/symbol" complexity rule that rejects legitimate PINs.
- [ ] Surface iteration cost in `Settings → Privacy & Security` (min 100k).
- [ ] Add a UI toggle gating biometric option behind `LAContext.canEvaluatePolicy`.

**🧪 Verify:** unit test that `123456` is accepted and lockout counter behaves on 5 misses.

---

## P2 — Quality, polish, perf (10 tasks · ~10–14 days)

### P2-01 Universal Links primary path

> 📎 §4.3
> ⏱ ~1.5 day · Status: ⬜
> Acceptance: associated domains entitlement + `apple-app-site-association` template + `OAuthCallbackRouter.handleUniversalLink` exercised; fallback to `core://` only when UL unavailable.

### P2-02 Markdown export (Phase 14-01)

> 📎 §4.8
> ⏱ ~2 days · Status: ⬜
> Acceptance: `MarkdownExporter` produces a deterministic ZIP with `README.md` / `sources/<>.md` (no secrets) / `dashboards/<>.md` / `generated/`. Stable file ordering for git-diff friendliness.

### P2-03 Test/Pipeline generation (Phase 13)

> 📎 §4.14
> ⏱ ~3 days · Status: ⬜
> Acceptance: deterministic `*.curl` from JSON schema (no AI). LLM-driven `*.sh` + `*.json` pipelines gated behind configured AI provider. CSV fixture generator + runner per §4.14.2+. "Generated" tab in UI.

### P2-04 Real lazy-mount for the dashboard grid (Phase 07-01 hardening)

> 📎 §4.5 ("100+ cards @ 60 FPS via `LazyVGrid` + id-based identity")
> ⏱ ~1 day · Status: ⬜
> Acceptance: switch from `ForEach` over all cards to `LazyVGrid` with stable `id`; isolate per-card `@State` so neighbour edits don't re-render. Profile with 200 synthetic cards: ≥ 60 FPS scroll.

### P2-05 Schema-driven complex forms (07-03 / 07-04)

> 📎 §4.5
> ⏱ ~3 days · Status: ⬜
> Acceptance: `oneOf`/`anyOf` discriminator picker (drops state from previous branch on switch — research: Retool #26857); `array` repeater + tag-input; recursive `object` with depth limit; binary upload via `NSOpenPanel`; JSON-fallback editor for over-complex schemas.

### P2-06 Multi-dashboard switcher (07-05)

> 📎 §4.5
> ⏱ ~1 day · Status: ⬜

### P2-07 Project delete confirmation UX (10-01 hardening)

> 📎 §4.11+
> ⏱ ~1 day · Status: ⬜
> Acceptance: NSAlert .critical, type-to-confirm, 5-second cooldown countdown in the destructive button label, "I understand this is irreversible" checkbox; soft-delete to Trash by default; option-click for "Delete permanently".

### P2-08 Sparkle integration (Phase 14-02)

> 📎 §5 / §7
> ⏱ ~1 day · Status: ⬜
> Acceptance: actually `import Sparkle` (the package is in `project.yml` but never imported); EdDSA appcast at `https://core.app/appcast.xml`; opt-out toggle in `Settings → Updates`.

### P2-09 Codesign + notarize + .dmg (Phase 14-02 / 14-03)

> ⏱ ~1.5 day · Status: ⬜
> Acceptance: GitHub Actions workflow that runs `codesign --options runtime` + `notarytool submit --wait` on a tagged release; `make-dmg.sh` produces a notarized DMG; release-checklist doc.

### P2-10 Coverage push: OAuth, Execution, AI, Forms

> ⏱ ~3 days · Status: ⬜
> Acceptance: ≥ 80 % line coverage on new tasks (matches the per-task SDLC bar in `docs/plans/README.md:248`). Replace the two placeholder tests in `CORETests/CORECoreTests.swift` and `COREUITests/COREUITests.swift`.

---

## Bug-fix backlog (independent of phase work)

These are small but should land alongside the relevant P0/P1 task to keep diffs scoped.

| ID | File · Line | Issue | Effort |
|---|---|---|---|
| B-01 | `LLMExtractor.swift:199` | `fatalError()` inside TaskGroup closure — replace with `throw` or `return ChunkResult.empty`. | ✅ Fixed |
| B-02 | `MigrationCoordinator.swift:82,91` | File written as `.sqlite.gz` but is a plain `copyItem` — actually gzip via `Compression` framework, or rename to `.sqlite`. | ✅ Fixed |
| B-03 | `KeychainService.swift:367` | `deleteAll(...)` always returns `1` instead of the real count. | ✅ Fixed |
| B-04 | `KeychainService.swift:259` | `load(account:)` overload synthesises a fresh UUID — confusing. Document or remove. | Noted |
| B-05 | `OAuthCallbackRouter.swift:8` | `actor … : @unchecked Sendable` — `actor` is already `Sendable`, drop `@unchecked`. | ✅ Fixed |
| B-06 | `CoreApp.swift:11` | `nonisolated(unsafe) static weak var shared` — drop unsafe; expose via `MainActor`-bound singleton. | Partially Fixed |
| B-07 | `OAuthCoordinator.swift:42–56` | `AccessTokenStream.AsyncIterator.next()` returns `nil // Placeholder` — broadcast doesn't work; replace with the actor's real `tokenStream`. | ✅ Fixed |
| B-08 | `CoreApp.swift:88–97` | Fallback in-memory `ModelContainer` uses an incomplete schema (missing `User`, `Credential`, `AISettings`, `AIProvider`, `GeneratedArtifact`). Either include all `@Model` types or drop the fallback. | ✅ Fixed |
| B-09 | `OpenAIClient.swift`, `AnthropicOllamaClients.swift` | Verify retries on 429 honour `Retry-After` and back off exponentially per §4.2 step 6. | Not verified |
| B-10 | `MigrationCoordinator.swift:175` | `print("Failed to cleanup old snapshots: \(error)")` — route through `Logger`. | ✅ Fixed |
| B-11 | Both `lefthook.yml` AND `.pre-commit-config.yaml` exist | Pick one. Decision needed. | ✅ Fixed (kept .pre-commit-config.yaml) |

---

## Suggested execution order (single engineer, sequential)

```
Sprint 1 (~5 d):  P0-05 (truthful dashboard) → P0-04 (access group) → P0-01 (secrets to Keychain) → B-01..B-06
Sprint 2 (~5 d):  P0-02 (state validation) → P0-03 (redirect URI wiring) → P1-12 (passcode) → B-07
Sprint 3 (~5 d):  P1-04 (AuditStore) → P1-05 (retention)
Sprint 4 (~5 d):  P1-06 (Audit UI) → P1-11 (BudgetTracker fix)
Sprint 5 (~5 d):  P1-01 (OpenAPI parser) → P1-02 (Postman)
Sprint 6 (~5 d):  P1-03 (Source-create UI) → P1-10 (ExecutionEngine completeness)
Sprint 7 (~5 d):  P1-07 (auto-save + snapshots) → P1-09 (orphan UX)
Sprint 8 (~5 d):  P1-08 (re-ingest)
Sprint 9 (~5 d):  P2-04 / P2-05 (lazy-mount + complex forms)
Sprint 10 (~5 d): P2-02 / P2-03 (markdown export + test gen)
Sprint 11 (~5 d): P2-01 / P2-06 / P2-07 (UL, multi-dashboard, delete UX)
Sprint 12 (~5 d): P2-08 / P2-09 (Sparkle + dmg) → P2-10 (coverage)
```

Total: ~12 sprints (~12 weeks) for a single engineer to bring the codebase honestly to MVP.

For a 2-engineer team, P0 fronts and P1-04..06 (audit) can run in parallel with P1-01..03 (importers), shaving ~3–4 weeks.

---

## Definition of done for this remediation

- [ ] All P0 tasks merged. Every plan task file's `Status:` reflects code reality.
- [ ] All P1 tasks merged. The dashboard in `docs/plans/README.md` shows ≥ 90 % done **and** `scripts/verify-plan-status.sh` passes.
- [ ] Coverage on `CORECore` ≥ 80 % (current: ~10 % by file count).
- [ ] No `fatalError` in non-test code paths.
- [ ] `swiftlint --strict` and `swift-format lint -r .` clean.
- [ ] Manual smoke: import OpenAPI → configure OAuth → execute card → see audit entry → recover after `kill -9`.
