# Predicted Issues for CORE — Synthesis Report

> **Date:** 2026-05-08
> **Sources:** 5 parallel research agents that analyzed competitors and known pitfalls
> **Method:** Web search through GitHub issues, blog post-mortems, forums, RFCs, Apple Developer Forums; pattern matching against `main.spec.md` v0.3
>
> Summarizes `research-api-clients.md` (12 patterns), `research-lowcode.md` (10 patterns), `research-llm-oauth.md` (16 patterns), `research-macos-platform.md` (34 patterns), `research-direct-analogues.md` (12 patterns).
>
> **Goal:** Predict the issues CORE will face based on how these same issues manifested in competitors, and identify which require **urgent spec edits before implementation begins**.

---

## Executive summary

- **70+ unique patterns** intersect across 5 research reports.
- **24 patterns closed by spec** (often better than competitors; the strongest — §4.3 OAuth-coordinator, §4.6+ audit toggle with debug-nudge, §4.12 re-ingest, §4.10 cross-machine fallback).
- **18 patterns partially closed** — require wording clarification in existing sections.
- **12 patterns open** — require **new paragraphs or sections** before merging the spec into implementation-ready.
- **2 patterns are strategic moats** (CORS-bypass, local-first), worth elevating to marketing positioning.

**Direct analogues for CORE (intersection {API doc → curated card UI + native macOS + LLM extraction from text}) — DO NOT EXIST.** The closest is Apidog, but it is web/Electron and lacks LLM extraction from text. GPT Actions validates the "1 endpoint = 1 card" concept but is constrained to 30 ops / 1 MB / no localhost. This **confirms the market gap**.

---

## Strengths of the specification (already better than competitors)

| Pattern | How CORE mitigates | How competitors failed |
|---|---|---|
| OAuth refresh burnout | §4.3 proactive ≤30s + 1 reactive retry + actor-coordinator | Bruno #3500/#4406, Insomnia #5798/#5722, n8n race on concurrent refreshes |
| Schema-drift card rot | §4.12 4-bucket diff + §4.5+ orphan rebind picker | ToolJet #9990, Bruno #3684, Stainless DSL drift |
| Cross-machine sync = leaked secrets | §4.7 device-bound Keychain + §4.10 "no portable secrets in MVP" | Insomnia "Local Vault → Cloud silent-revert" incident |
| Free-tier LLM cost surprise | §4.13 pre-flight $-estimate + §4.9 monthly budget + §4.13.2+ section opt-out | Mintlify forum, Stoplight free-tier rage-quits |
| OAuth orphan secrets | §4.3 revocation + §4.11.7 Keychain cleanup | Authentik #16398, orchestration without revoke |
| PII in audit logs | §4.6+ per-Source `log_payloads=false` + 1-hour debug nudge | Postman Lobsters secrets-logging incident, Retool default verbose logs |
| CORS pain | §4.6 native URLSession (zero CORS) | Scalar web/RapiDoc/Bump.sh — all struggle with CORS on enterprise APIs |
| Auto-derived admin without curation | §4.4 user curates each Action as a card | Forest Admin / API Platform Admin — both had problems with overly aggressive auto-derivation |

---

## Critical gaps — require spec edits before MVP

Each fix is tagged with severity (BLOCKING / DEGRADED), the source research report, and the proposed location in the spec.

### G-P1 [BLOCKING] OAuth refresh — race condition on parallel requests

**Source:** research-llm-oauth.md (B4); research-lowcode.md (n8n#1695 Microsoft Entra invalidates old refresh token).

**What:** If 5 cards on the same Source start simultaneously and the token has expired — without a mutex all 5 will attempt refresh in parallel. On IdPs with refresh-token rotation (Entra, Auth0 with token rotation) this leads to a situation where 4 of 5 requests get `invalid_grant` because their refresh has already been invalidated by the first successful call.

**Fix in §4.3 OAuth:** add "**Per-Source refresh-mutex**: all refresh operations for a single Source-Credential are serialized through `actor OAuthCoordinator`. Concurrent requests wait for the first refresh; the new access-token is broadcast via `AsyncStream`. The refresh-token is rotated atomically — the old session is read from Keychain, the new one is written in a single `SecItemUpdate`."

### G-P2 [BLOCKING] OAuth reactive trigger only on 401 — misses 403 + invalid_token

**Source:** research-lowcode.md (n8n#18517).

**What:** Many APIs return `403 Forbidden` with body `{"error":"invalid_token","error_description":"token expired"}` instead of 401. CORE-spec in §4.3 misses this and the card fails.

**Fix in §4.3 "Reactive" refresh:** replace "if upstream returns `401 Unauthorized`" with "if upstream returns `401 Unauthorized` OR `403 Forbidden` with body matching `invalid_token|token_expired|expired_token` (regex on JSON `error`/`error_description` fields OR on plain-text body), CORE performs one automatic refresh + retry attempt".

### G-P3 [BLOCKING] URL-scheme hijacking — multiple apps can register `core://`

**Source:** research-llm-oauth.md (B2, Evan Connelly tweet, flutter/flutter#132997).

**What:** macOS allows multiple .app bundles to register the same URL scheme. A malicious app can register `core://` and intercept the OAuth callback with the authorization code. PKCE protects against the subsequent token-exchange (the attacker doesn't have the `code_verifier`), but the **state parameter may be exposed**.

**Fix in §4.3 OAuth:** add "**Anti-hijacking checks:**
1. CORE uses **Universal Links** (`https://core.app/oauth/callback/<source-id>`) as the primary redirect; the custom scheme `core://` is a fallback only when Universal Links are unavailable (offline-imp).
2. Custom-scheme callback — mandatory `state` validation (32 bytes of entropy, Keychain-stored) BEFORE token-exchange.
3. If `code_verifier` is missing from Keychain (callback without a prior authorize step — a sign of hijack) — alert the user 'Suspected authorization interception' and cancel the flow."

### G-P4 [BLOCKING] SwiftData without VersionedSchema — migration breaks 10k+ Actions

**Source:** research-macos-platform.md (Section 3, multiple citations).

**What:** §8 has `@Model class Action` without `VersionedSchema`/`MigrationPlan`. On v1.0 → v1.1 (adding `isDeprecated`, `deprecatedAt`, new relations) the migration of 50k Actions can corrupt the store.

**Fix in §8 and §10:** add "All `@Model` entities are defined as conformant to `VersionedSchema`. Every model change — a new `Schema` version + `MigrationPlan` chain. Before migration — auto-snapshot SwiftData store to `~/Library/Application Support/CORE/snapshots/pre-migration-<version>.sqlite`. Migration runs in a sandboxed copy; failure → rollback to snapshot with error toast 'Schema update failed. Data preserved in the previous state.'"

### G-P5 [BLOCKING] Lazy-render for 100+ cards — dashboard freeze

**Source:** research-api-clients.md (P3 Hoppscotch #3233/#5197); research-lowcode.md (Appsmith #34376, Budibase #4253).

**What:** §4.5 describes a grid dashboard without an explicit rendering policy. With 100+ cards and no virtualization, SwiftUI freezes scroll/edit. Hoppscotch and Appsmith struggled with this for a long time.

**Fix in §4.5 and §5:**
1. In §4.5 add: "Off-screen cards **execute in lazy-mount mode**: only header+badge in the DOM/SwiftUI tree, the form body mounts on `.onAppear`. Each Card.form-state is isolated (own `@State`/`@Observable`); changing input on one card does not retrigger rendering of neighbors."
2. In §5 NFR add: "Dashboard renders **100 cards** at 60 FPS scroll; cold-open <1.5 s to interactivity; **soft cap 300 cards/dashboard** with a warning banner when exceeded."

### G-P6 [BLOCKING] Mac App Store sandbox — Keychain access groups can break

**Source:** research-api-clients.md (P10); research-macos-platform.md (Sections 1, 2, 4).

**What:** §5 says "optional distribution through Mac App Store". But MAS sandbox can block:
- Keychain access group `<TEAM_ID>.com.core.shared` (requires exact entitlement)
- Custom URL scheme `core://` (requires `LSItemContentTypes`)
- `NSSavePanel` for arbitrary paths without security-scoped bookmarks
- ASWebAuthenticationSession works, but `prefersEphemeralWebBrowserSession` has quirks in sandbox

**Fix in §5 and §9:**
1. §5: clarify "Distribution — **MVP: Developer ID + .dmg** with notarization, without Mac App Store. MAS — a separate dedicated effort in v1.x with full sandbox review (entitlements, security-scoped bookmarks, file-system gateway)."
2. §9: move "Mac App Store distribution" to v1.2 with entitlements checklist.

### G-P7 [BLOCKING] Sparkle auto-update missing in §7 — users will be stuck on v0.1

**Source:** research-macos-platform.md (Section 5).

**What:** §7 doesn't mention Sparkle. Without auto-update, Developer ID users will manually download the .dmg and miss security fixes. This is a key reason the Bruno community is anxious.

**Fix in §7:** add the line "**Auto-update** | **Sparkle 2.x** with EdDSA signing, opt-out in Settings | self-hosted feed `https://core.app/appcast.xml`; transition to in-app for MAS builds (absent in MVP)."

### G-P8 [BLOCKING] Per-Source refresh-rotation — old refresh-token gets overwritten

**Source:** research-llm-oauth.md (B5, MSAL #970/#588).

**What:** On rotation the new refresh-token must be saved before the old one is called. If the order is mixed up (CORE makes the call, then writes — call fails because the new token has already invalidated the old) — the user is in a dead state.

**Fix in §4.3 OAuth:** add "**Refresh-rotation atomicity:** on `refresh_token_response` containing a new `refresh_token`, CORE first writes the new token to Keychain (`SecItemUpdate`), then uses the new one in the next request. If the Keychain write failed — the old refresh remains valid (idempotent)."

### G-P9 [BLOCKING] Wake-from-sleep refresh-hook — token gets stuck expired in memory

**Source:** research-llm-oauth.md (B5).

**What:** Mac wakes from sleep, the user clicks Run. CORE uses the in-memory cached access-token, which is actually expired (sleep lasted >1 hour). The 401-retry will save it, but this adds latency.

**Fix in §4.3 OAuth:** add "**Wake-from-sleep handler:** CORE subscribes to `NSWorkspace.willSleepNotification` and `NSWorkspace.didWakeNotification`. On wake, all OAuth Sources check `expires_at`; if <5 minutes — proactive refresh in the background before the user attempts to click Run."

### G-P10 [BLOCKING] LLM extraction without secret-scrub — API keys in prompts

**Source:** research-llm-oauth.md (A6, OWASP LLM01:2025).

**What:** §4.2 says "paste raw text" — the user may accidentally paste documentation along with a real API key in curl examples. This text goes to the LLM provider (OpenAI/Anthropic) regardless.

**Fix in §4.2 step 4 (Extraction):** add "**Pre-prompt secret-scrub:** before sending a chunk to the LLM, a regex pipeline masks: bearer tokens (`bearer\s+[A-Za-z0-9._-]{20,}`), API keys (`(api[_-]?key|x-api-key)['"\s:=]+([A-Za-z0-9._-]{16,})`), AWS keys (`AKIA[0-9A-Z]{16}`), JWT (`eyJ[A-Za-z0-9._-]+`), private keys (`-----BEGIN`). Replaces them with `<REDACTED:bearer>` placeholders. The mask list is opt-out in Settings → Privacy. The audit log writes the chunk hash before and after scrub."

### G-P11 [DEGRADED] LLM hallucinated endpoints — without provenance link

**Source:** research-llm-oauth.md (A1); research-direct-analogues.md (Speakeasy parser blog).

**What:** §4.2 step 5 review screen shows candidates but doesn't show **where** the LLM took each endpoint from in the raw document. The user can't quickly verify hallucination.

**Fix in §4.2 step 5:** add "Each candidate shows a **collapsible 'Source span'** with the original raw-text fragment the LLM used for extraction. If the LLM returned an out-of-distribution span (cannot point to an exact substring in the chunk) — the candidate is automatically flagged as `low_confidence` with a red badge."

### G-P12 [DEGRADED] HTML comment-strip before LLM — invisible content in the prompt

**Source:** research-llm-oauth.md (A2).

**What:** §4.2 step 2 says "SwiftSoup strips nav/footer". But many sites have hidden HTML comments with internal-only data, which SwiftSoup does not remove by default.

**Fix in §4.2 step 2:** add "**HTML normalization** before LLM: SwiftSoup is configured with `Whitelist.relaxed()` PLUS removal of `<!-- ... -->` comments, `<noscript>` content, `data-*` attributes, `style=""` inline. `<script>`/`<style>` blocks are removed entirely, not merely zeroed out."

### G-P13 [DEGRADED] Time Machine restore — Keychain items break silently

**Source:** research-macos-platform.md (Section 4).

**What:** §4.10 says "MVP cross-machine = reinstall". But if the user does a **Time Machine restore** to a new Mac, the Keychain snapshot is migrated, but `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` items become inaccessible. CORE opens, sees refs, breaks silently.

**Fix in §4.10:** add "**Detect cross-device Keychain transfer:** on startup CORE checks whether all `keychainItemRef`s from SwiftData exist in Keychain. If ≥30% are missing (other explanations are unlikely) — banner 'Migration to a new Mac detected. Credentials are unavailable. Reconfigure auth for each Source.' with a 'Review Sources without auth' button."

### G-P14 [DEGRADED] Multipart redirect/restream policy not described

**Source:** research-api-clients.md (P7); research-direct-analogues.md (RJSF).

**What:** §4.6 doesn't describe what happens with `multipart/form-data` POST on an upstream 307/308 redirect. Bruno had a regression (#3723, #6745) where the body was not restreamed and files were lost.

**Fix in §4.6:** add "**Multipart redirect policy:** for `multipart/form-data` requests, CORE always respects `URLRequest.HTTPShouldUsePipelining = false` and manually re-streams the body on 307/308. For `Content-Length`-known requests — tracked via `URLSession.uploadTask(with:fromFile:)` with `Progress.fractionCompleted`. On a redirect from POST → GET (302/303) — warn the user 'Upstream changed method to GET, body not transmitted'."

### G-P15 [DEGRADED] oneOf Picker — form state not reset on branch change

**Source:** research-lowcode.md (Retool forum #26857).

**What:** §4.5 describes "variant selector + dynamic render" for oneOf, but doesn't say what happens to hidden fields of the previous branch. Retool had a bug where hidden state leaked into the submitted payload.

**Fix in §4.5:** add "**oneOf branch-switch:** on `discriminator` Picker change — fields of the previous branch are **removed from form-state**, not just hidden visually. Submit includes only fields of the current branch. The user is warned via `NSAlert` 'Type change will reset data of the previous variant' with Cancel."

### G-P16 [DEGRADED] Form-input debouncing — extra re-validate on each character

**Source:** research-direct-analogues.md (RJSF #3715/#4203).

**What:** §4.5 doesn't specify input debouncing. RJSF/Formly had perf regressions from re-render on keypress.

**Fix in §4.5:** add "Form input — **debounce 200 ms on validation and re-render**; final validation on blur and submit. Required-field detection — instant (no debounce)."

### G-P17 [DEGRADED] Headers leak via debug-nudge without redact

**Source:** research-api-clients.md (P5).

**What:** §4.6+ debug-nudge enables `log_payloads=true` for 1 hour. But the payload may contain `Authorization: Bearer <real-token>` — and the audit log stores it in plaintext.

**Fix in §4.6+ debug-nudge section:** add "When `log_payloads=true`, the audit logger MUST STILL pass through a **redact pipeline**: masks `Authorization`, `Cookie`, `X-API-Key`, `Set-Cookie` headers, plus the regex secret-scrub from §4.2 G-P10. Only the body (request/response body) is stored fully — that is what the user is debugging."

### G-P18 [DEGRADED] DAG-modeling for action chaining — needed BEFORE v2.0

**Source:** research-lowcode.md (Retool onSuccess hidden coupling, n8n data-shape #1 user pain).

**What:** §9 v2.0 "Action chaining" — without architectural design now will turn into pain at impl. Both Retool and n8n have years-old issues.

**Fix in §10 risks:** add risk "**Chaining in v2.0 is a high-risk feature.** Introduce only with explicit DAG model: `Card.dependsOn: [CardId]`, `Card.outputBinding: jq-expression`, save-time cycle detection, clear items-vs-single contract. **Do not begin v2.0 chaining without an RFC.**"

### G-P19 [DEGRADED] Plugin/extension API absent — adoption risk in 2 years

**Source:** research-api-clients.md (P12); research-lowcode.md (Appsmith #2033 since 2021).

**What:** §2.2 deliberately has no plugins. But in 1–2 years users will ask (validation hooks, custom auth, custom response renderers).

**Fix in §9 roadmap:** add to v1.2 the entry "Plugin API — Swift dynamically loaded plugins for: pre-request transforms, response renderers, custom auth providers. Sandbox: a separate XPC process with restricted entitlements."

### G-P20 [DEGRADED] Crash-reporter without opt-in — privacy risk on first runs

**Source:** research-macos-platform.md (Section 6).

**What:** §5 "Crashlytics (opt.)" — but §4.7 first-run has no consent screen. If CORE sends crashes by default — privacy violation.

**Fix in §4.7 first-run UX:** add to the Welcome step "Toggle 'Send anonymous crash reports' — **off by default**. An expandable block 'What we collect?' with a concrete list (stack trace, OS version, CPU arch — without user content, without URLs, without headers, without Source name). In Settings → Privacy can always be toggled."

---

## Strategic moats (turn into marketing)

### M1 — CORS doesn't exist

CORE is native, not a browser. Every web competitor (Scalar, RapiDoc, Bump.sh, Hoppscotch web, Postman web) breaks on enterprise-VPN APIs and APIs without CORS headers. CORE doesn't. **Marketing copy:** "Use any internal API your VPN can reach. No CORS. No proxy. No 'why isn't this working in browser?'"

### M2 — Local-first survives vendor death

Internal.io's 2023 shutdown left users orphaned. CORE data lives locally, outside any cloud. **Marketing copy:** "Your dashboards survive even if we don't."

### M3 — Nobody covers LLM extraction from text into a card dashboard

Not Apidog, not Mintlify, not Stoplight, not Postman. GPT Actions is the closest, but constrained to 30 ops. **Marketing copy:** "Paste any vendor's docs page. Get cards in 30 seconds."

---

## Implementation plan for fixes

| Fix ID | Severity | Session | Effort |
|---|---|---|---|
| G-P1 OAuth refresh-mutex | BLOCKING | Now | 30 min spec edit |
| G-P2 403+invalid_token | BLOCKING | Now | 5 min spec edit |
| G-P3 URL-scheme hijacking | BLOCKING | Now | 30 min spec edit |
| G-P4 SwiftData VersionedSchema | BLOCKING | Now | 20 min spec edit |
| G-P5 Lazy-render NFR | BLOCKING | Now | 15 min spec edit |
| G-P6 MAS deferred | BLOCKING | Now | 10 min spec edit |
| G-P7 Sparkle auto-update | BLOCKING | Now | 5 min spec edit |
| G-P8 Refresh-rotation atomicity | BLOCKING | Now | 10 min spec edit |
| G-P9 Wake-from-sleep | BLOCKING | Now | 10 min spec edit |
| G-P10 LLM secret-scrub | BLOCKING | Now | 15 min spec edit |
| G-P11–G-P20 | DEGRADED | This round (for P11, P12, P13, P15, P16, P17, P20) or next (P14, P18, P19) | 30–45 min |

All spec edits do not change the architecture; they only clarify existing sections or add short subsections.

---

## Outstanding open questions for the product owner

1. **MAS or Developer ID only?** The decision is critical for §5.
2. **Universal Links — `https://core.app` or another domain?** Requires a real domain with an `apple-app-site-association` file — an operational requirement.
3. **Crash-reporter provider** — Sentry SaaS, self-hosted Sentry, OSLog only? Privacy implications differ.
4. **Sparkle feed-host** — `https://core.app/appcast.xml` (requires a domain, S3 bucket for DMG artifacts).
5. **Plugin API in v1.2** — priority vs cross-platform in v2.0?

---

## Research files

- `research-api-clients.md` — Bruno/Hoppscotch/Insomnia/Paw/Yaak/Apidog/Postman patterns
- `research-lowcode.md` — Retool/Tooljet/Appsmith/Budibase/n8n patterns
- `research-llm-oauth.md` — Mintlify/Stoplight/ASWebAuthSession/PKCE patterns
- `research-macos-platform.md` — Notarization/MAS/SwiftData/Keychain/Sparkle patterns
- `research-direct-analogues.md` — Apidog/Scalar/Forest Admin/GPT Actions/Backstage patterns
