# Competitive review of API clients — patterns that threaten CORE

Source: GitHub issues, Postman Community, Apidog Forum, G2, dev blogs. Searching for patterns that threaten CORE specifically because of its native-macOS + schema-driven + LLM-extraction architecture.

---

## 1. Bruno (`usebruno/bruno`)

- **OAuth2 refresh breaks after updates.** The authorization-code+PKCE flow stopped working in v2.0.x — Bruno doesn't reach the token endpoint after callback (#4406, [#1901](https://github.com/usebruno/bruno/issues/1901)).
- **Refresh instead of using the token.** Every request triggers a new refresh instead of using the valid access ([#3500](https://github.com/usebruno/bruno/issues/3500), [#7565](https://github.com/usebruno/bruno/issues/7565)).
- **No token reset when changing environment** — users are forced to restart the app ([#4392](https://github.com/usebruno/bruno/issues/4392), [#2437](https://github.com/usebruno/bruno/issues/2437)).
- **Multipart upload breaks** after version 1.37 ([#3723](https://github.com/usebruno/bruno/issues/3723), [#6745](https://github.com/usebruno/bruno/issues/6745)).
- **Re-import of OpenAPI on top of an existing collection is missing** — users delete and recreate ([#3684](https://github.com/usebruno/bruno/issues/3684)); imports fail on missing `title`, default values are not pulled in ([#4853](https://github.com/usebruno/bruno/issues/4853), [#5866](https://github.com/usebruno/bruno/issues/5866)).
- **Tooltip exposes a secret** — a secret-typed variable is shown in the tooltip ([#5454](https://github.com/usebruno/bruno/issues/5454)).
- Top feature requests: auto-import OpenAPI from URL ([#1354](https://github.com/usebruno/bruno/issues/1354)), upsert-on-import, reset-token-per-script.

## 2. Hoppscotch (`hoppscotch/hoppscotch`)

- **Lag on collections of 100+ endpoints** — 6–10 s just to open ([#3233](https://github.com/hoppscotch/hoppscotch/issues/3233)).
- **Import of large Postman collections fails** — Firebase 10MB limit ([#5537](https://github.com/hoppscotch/hoppscotch/issues/5537), [#6037](https://github.com/hoppscotch/hoppscotch/issues/6037)).
- **Tab-switch lag after the 2025.6 release** ([#5197](https://github.com/hoppscotch/hoppscotch/issues/5197)).
- **Workspace doesn't sync between web/desktop, session expiration, CORS errors** ([#5491](https://github.com/hoppscotch/hoppscotch/issues/5491)).
- **Collections view doesn't refresh after adding a request** ([#3331](https://github.com/hoppscotch/hoppscotch/issues/3331)).
- Top FRs: Swagger import from URL ([#2260](https://github.com/hoppscotch/hoppscotch/issues/2260)), extended OpenAPI ([#470](https://github.com/liyasthomas/postwoman/issues/470)), assertions without paywall.

## 3. Insomnia (`Kong/insomnia`)

- **OAuth2 refresh fails with 400** ([#5798](https://github.com/Kong/insomnia/issues/5798)); Auth Code broken after v2022.7.5 ([#5722](https://github.com/Kong/insomnia/issues/5722), [#5670](https://github.com/Kong/insomnia/issues/5670)).
- **Stale OAuth token after clear-session** — old tokens are registered even after account change ([#8374](https://github.com/Kong/insomnia/issues/8374)).
- **Local Vault silently reverts to Cloud Sync** when project settings are opened — a direct secret-leak threat.
- **Multipart freezes in a redirect loop** ([#8398](https://github.com/Kong/insomnia/issues/8398)); content-type without boundary breaks parse ([#4021](https://github.com/Kong/insomnia/issues/4021)).
- **Mime detection is wrong** for `.jfif` etc. ([#6709](https://github.com/Kong/insomnia/issues/6709)).
- Top FRs: SSE+GraphQL multipart ([#9791](https://github.com/Kong/insomnia/issues/9791)), multi-file in a single multipart field ([#1659](https://github.com/Kong/insomnia/issues/1659), [#5042](https://github.com/Kong/insomnia/issues/5042)).

## 4. Paw / RapidAPI for Mac

- Fewer public issues (private tracker), but release notes show recurring fixes: **OAuth2 with non-ASCII client_id/secret** broke, **content-type without `charset=utf-8`** broke token endpoints.
- **Rebrand Paw → RapidAPI for Mac → uncertain future** after joining RapidAPI per the [blog](https://rapidapi.com/blog/paw-now-rapidapi-for-mac/) — users complain about a slowdown in releases.
- **Schema import (Swagger 2.0/OpenAPI 3) generates duplicates** — repeated import is not idempotent.

## 5. Postman desktop

- **RAM/CPU bloat:** 16 GB on a collection of 1241 requests ([#2440](https://github.com/postmanlabs/postman-app-support/issues/2440)); typing lag, idle CPU 50–60% ([#7294](https://github.com/postmanlabs/postman-app-support/issues/7294), [#8761](https://github.com/postmanlabs/postman-app-support/issues/8761), [HN](https://news.ycombinator.com/item?id=30177337)).
- **Newman cache overflows in 2 hours** — Collection Runner becomes unmanageable.
- **Postman logs all secrets/env variables** to internal logs — ([Lobsters/loud incident](https://lobste.rs/s/tudmqv/postman_is_logging_all_your_secrets)).
- **Hidden secret is copied from a tooltip as plain JSON** ([#13021](https://github.com/postmanlabs/postman-app-support/issues/13021)).
- **"Initial experience: unresponsive, slow, no proper search"** — a constant complaint on the forum.

## 6. Yaak (`mountain-loop/yaak`)

The tracker is `feedback.yaak.app`, GitHub issues are mostly private. Early reviews note: peripheral **Tauri WebView glitches**, slow cold start on Intel Mac, missing import/export of Postman environments, no Mac App Store build (only direct dmg), complaints about **OAuth refresh edge cases for non-standard redirect_uri**.

## 7. Apidog

- **Lag in the script and payload editor** — letters/cursor jitter ([G2](https://www.g2.com/products/apidog/reviews?qs=pros-and-cons)).
- **Versioning is weak**, OAS export does not give a persistent link, zip export is a paid feature.
- **Small community**, learning curve for advanced features.
- Persistent wishes: ["permanent OAS link"], free zip export, easier integration with SCM.

---

## Patterns catalog (cross-tool)

### P1. OAuth refresh-token burnout
**Who:** Bruno, Insomnia, Paw. **Root:** one coordinator per collection without locking parallel refreshes; race conditions between script and UI; failure to distinguish `proactive` vs `reactive` refresh. **Prediction for CORE:** §4.3 describes **proactive (≤30 s) + exactly one reactive attempt** through `OAuthCoordinator` (actor) — mitigation is in place. Risk remains in LLM-extracted Sources, where `revocation_endpoint` and `expires_in` are guessed (§4.3 "entered by user"). Recommendation: add fixture tests modeling Bruno-#3500 ("refresh-instead-of-use") and Insomnia-#8374 (stale token after clear).

### P2. Schema-drift card rot (re-import deletes user work)
**Who:** Bruno (#3684), Postman, Hoppscotch, Paw. **Root:** import = wipe+recreate; default values, environments, scripts are not preserved. **Prediction for CORE:** §4.12 (transactional diff with Added/Removed/Changed/Unchanged buckets + per-bucket bulk actions) and §4.5+ (orphan cards) — this is a **direct counter-example** to Bruno's scenario. Well mitigated, **provided** that `operationId` matching works; if upstream strips `operationId`, fallback to `(method,path)` + Levenshtein may produce false-positive renames on REST APIs with generic paths (`/v1/users/{id}`). Add unit tests for rename suggestion ≥80% and UX acceptance for confirm.

### P3. Large-collection scroll/tab lag
**Who:** Hoppscotch (#3233, #5197), Postman. **Root:** Vue/Electron list-render without virtualization; eager-load of all forms. **Prediction for CORE:** §5 NFR promises "50+ simultaneous cards", but §4.5 describes a **12-column adaptive grid** without an explicit mention of lazy rendering of off-screen forms. **Vulnerable:** SwiftUI `LazyVGrid` is required explicitly; ResultPanelViewModel with streaming SSE for 50 cards simultaneously can saturate the main thread. Add an explicit NFR in §5: "off-viewport cards do not perform form-binding until scroll-in".

### P4. Secrets in exported JSON / git
**Who:** Bruno (env file is committable by default), Postman, Apidog. **Root:** sharing collections = sharing secrets; tooltip leak (#5454, #13021). **Prediction for CORE:** §4.3 — Keychain-only storage + mask `••••<last4>`, §4.8 — Markdown export **without** secrets, §4.10 v1.1 — three modes (`none/password-encrypted/keychain-bound`). Strong position. **Vulnerable:** Sample project in Welcome (§4.7+) and `.corebundle` in `none` mode — a hard block on iCloud Drive is required if the bundle is not stripped (§4.10 already pins this; verify with a QA test).

### P5. Headers / payloads leak into UI logs
**Who:** Postman ([Lobsters incident](https://lobste.rs/s/tudmqv/postman_is_logging_all_your_secrets)), Insomnia, Bruno tooltip. **Root:** debug logs dump the entire request without redaction. **Prediction for CORE:** §4.3 "mask `••••<last4>` before `os.Logger`" + §4.6+ per-Source `log_payloads = false` by default. Good. **Vulnerable:** §4.6+ debug-nudge "Enable payload logging for 1 hour" — excellent UX, but leaves a window in which SAML token, `Authorization: Bearer` end up in audit. A separate redact pipeline is needed **even when `log_payloads=true`** (header allow/deny list).

### P6. Cross-machine sync = leaked secrets
**Who:** Insomnia (Local Vault → Cloud sync revert), Hoppscotch (workspace not syncing), Postman. **Root:** cloud sync turns on silently; secrets travel with it. **Prediction for CORE:** §4.7 deliberately rejects sync in MVP; §4.10 MVP cross-machine = manual replay + Markdown — this is **defense by design**, but §4.10 v1.1 iCloud Drive bundle requires an **explicit UI block** for `none` mode (planned) and an **explicit modal** about missing creds for `keychain-bound` (also planned). Verify that no silent fallback to CloudKit appears.

### P7. Multipart / file upload regressions
**Who:** Bruno (#3723, #6745), Insomnia (#8398, #4021, #6709). **Root:** boundary re-signing, incorrect `content-type detection`, redirect loops with streamed body. **Prediction for CORE:** §4.5 "binary/file → NSOpenPanel", §4.6 "`URLSession.data/bytes/download`" — native stack that does not suffer JS multipart quirks. **Vulnerable:** redirect handling is not described explicitly; for multipart uploads with 307/308 and re-streaming body, a test case is needed. §4.6 contains no policy for `URLRequest.httpShouldHandleCookies` — for not-yet-streamed body redirect can re-read the file handle (URLSession caches body-stream); should be described.

### P8. SSE / streaming response gaps
**Who:** Insomnia (#9791 GraphQL+SSE FR), Bruno (partial support), Hoppscotch. **Root:** EventSource/chunked parser on Electron WebView has quirks with backpressure. **Prediction for CORE:** §4.6 "`URLSession.bytes(for:)` → AsyncSequence" — native and correct; §4.5 "incremental render" — built in. Good. **Vulnerable:** on 50 parallel SSE from §5, main-thread frame-rate drop; will need `Task.detached` + back-pressure via bounded channel in `ResultPanelViewModel`. Add an NFR.

### P9. Free-tier LLM cost surprise
**Who:** Apidog, Postman AI. **Root:** AI generation without cost preview. **Prediction for CORE:** §4.13 pre-flight (tokens + $) + §4.9 monthly budget cap + §4.13.2+ section-level opt-out + §4.13.4 hash cache — **strongly mitigated**. Even so: on repeat extraction for large docs (Stripe, AWS) the user may forget to carefully read the `Selected: N of M sections` checkboxes. Defense: a hard block on running if estimated > 50% of remaining budget; currently the spec only highlights yellow at 80% (§4.9+).

### P10. Mac App Store sandbox blocks Keychain access groups
**Who:** a separate threat for CORE; all inspecting API clients in the App Store. **Root:** `<TEAM_ID>.com.core.shared` access group requires correct entitlement and profile, otherwise — `errSecMissingEntitlement` ([Microsoft Q&A](https://learn.microsoft.com/en-my/answers/questions/5578082/), [Apple Forums](https://developer.apple.com/forums/thread/67047)). **Prediction for CORE:** §5 "distribution… optionally through Mac App Store" leaves the dual model dmg vs MAS. The current spec **does not define whether ASWebAuthenticationSession with custom scheme `core://` is allowed in a sandboxed MAS build** — and Apple restricts custom URL schemes in sandbox and explicitly requires `com.apple.security.network.client`. Recommendation: lock in "MVP = Developer ID dmg only"; MAS only from v1.0 with a separate test matrix. Otherwise the first App Store review will be "credentials don't persist".

### P11. OAuth refresh-token expiry → orphan secret garbage
**Who:** Bruno (#7565), Insomnia. **Root:** on `invalid_grant`, local tokens remain "zombies", upstream revocation is absent. **Prediction for CORE:** §4.3 OAuth revocation (RFC 7009 + cleanup on `state_mismatch`) + §4.11.2 cascade + §4.11.7 `SecItemDelete` — full cycle. Strong. **Vulnerable:** for LLM-extracted Sources, `revocation_endpoint` is edited manually and easily left empty. Suggestion: best-effort discovery of `/.well-known/oauth-authorization-server` even for text-doc Sources on the first 200 to authorize.

### P12. Plugin/scripting ecosystem absence
**Who:** Yaak, Apidog (vs Postman). **Root:** Postman pre-request scripts and test scripts have become the de facto standard; alternatives without them lose the QA segment. **Prediction for CORE:** §2.2 explicitly "no built-in scheduler", §4.1 "pre-request scripts… not executed". **Vulnerable for adoption:** Postman migrants will lose the test runner. §4.14 (curl/sh/json + CSV-data-driven) partially substitutes, but without a JS runtime CORE will not cover "set header from previous response body". Plan in v2.0 "chained actions" (§9) — but in marketing for MVP emphasize that CORE is a **dashboard of executable cards**, not a Postman test replacement.

---

## Conclusion

CORE closes P1, P2, P4, P5, P6, P11 well at the design level. The hottest risks are **P3 (lazy form rendering)**, **P5 redact during temporary payload logging**, **P7 redirect handling for multipart**, **P8 SSE backpressure on 50 cards**, **P10 MAS sandbox** and **P12 brand positioning**. For all of them — **fixture tests with real-world IdPs (Auth0, Okta, GitHub)** are recommended, plus an early MAS test build, to avoid repeating the Insomnia 2022.7.x and Bruno 2.0.x regressions.
