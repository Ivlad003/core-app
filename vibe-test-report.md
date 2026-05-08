# Vibe Test Report — CORE (`main.spec.md`)

> **Date:** 2026-05-08
> **Subject of review:** `main.spec.md` (CORE v0.2)
> **Methodology:** vibe-testing (4 scenarios × 5–8 steps)

This report verifies whether the CORE specification is complete enough to begin implementation.
Each scenario is walked manually through the spec step by step; every
question must be answerable by reference to a section. Unanswered questions →
GAP, contradictions between sections → CONFLICT, fuzzy answers → AMBIGUITY.

---

## VT-1 — Marko, backend developer, OpenAPI URL, happy path with polymorphic schema

### Persona

**Marko** — backend developer at a mid-size product company. 7 years
of experience, reads OpenAPI specs daily, skeptical about magic. The first thing he
does is check what happens with `oneOf` / `discriminator`. Uses a MacBook Pro M2
(macOS 15).

### Environment

- **Client:** Native macOS app, SwiftUI build via `.dmg` or through Mac App Store.
- **Network:** office WiFi, stable.
- **Upstream API:** internal corporate service with 120 endpoints,
  OpenAPI 3.1 with polymorphic response schemas (`oneOf` by `kind`).
- **Auth:** bearer token, issued by an internal IDP.
- **AI:** not configured — Marko doesn't want to give an API key to an LLM provider.

### Goal

> "I want, in 10 minutes, to plug in the Swagger of our `payments-svc`, pick 8
> endpoints I most often hit by hand via `curl`, and get
> buttons for them. Without any LLM."

### Scenario Steps

#### Step 1: Marko creates a Project and adds a Source

Launches CORE for the first time. Logs in (email + password). Creates Project
"Payments". Adds Source: pastes the URL `https://payments.internal/openapi.json`.

**Primitives:**
- §1.1 (main flow), §3 (Project, Source), §4.1 (OpenAPI import),
  §4.7 (email+password sign-in), §6 (native architecture).

**Questions:**
- Q1.1: If this is a first launch and Marko doesn't have an account yet, where
  does he register? §4.7 describes only sign-in ("Email + password"), without an
  account-creation flow or "first-run" UX.
- Q1.2: §4.7 mentions `bcrypt`, `HTTP-only secure session cookies`, `CSRF`,
  `rate-limit on login attempts (5/min/IP)` — but §6 says it's a **native macOS
  app**, without server/HTTP. What of this is applicable locally?
- Q1.3: Login in a local app stores the user database where?
  If macOS is reinstalled, is the account lost? §4.7 and §8 don't explain.

#### Step 2: CORE parses OpenAPI 3.1 with $ref and $defects

The URL returns 4 MB of JSON. Some schemas have `$ref` to external files
(`./common.yaml`).

**Primitives:** §4.1 (Swift OpenAPI Generator or third-party Swift packages),
§5 (Parsing latency <3 s for 200 endpoints), §10 (risk #3 — polymorphic).

**Questions:**
- Q2.1: §4.1 says "resolution of `$ref`s" — are **external**
  `$ref`s (another file/URL) supported? Or only internal? The spec is silent.
- Q2.2: §7 proposes "Swift OpenAPI Generator / third-party Swift packages" — these
  are two different libraries with different OpenAPI 3.1 support. Which is mandatory?
  AMBIGUITY.
- Q2.3: What if parsing fails (schema error, invalid JSON)? What UI is
  shown to Marko? The spec doesn't describe import error states.

#### Step 3: CORE detects bearer auth and offers a configuration

`components.securitySchemes` contains `bearerAuth: {type: http, scheme: bearer}`.

**Primitives:** §4.1 (auth from `securitySchemes`), §4.3 (auth setup,
"Test connection").

**Questions:**
- Q3.1: §4.3 says "credentials encrypted via AES-256-GCM. Server-side key
  from env or KMS." But §6 — native macOS, keys in Keychain. CONFLICT: env/KMS
  vs Keychain.
- Q3.2: "Test connection" — how does CORE choose a "safe GET endpoint"
  automatically? By tag? First GET without path parameters? §4.3 says "selects
  or asks the user to select" — unclear when which strategy applies.

#### Step 4: Marko filters and selects 8 endpoints

Filters by tag `Charges`, picks 8 of 23.

**Primitives:** §4.4 (filters: method/prefix/tag/search, bulk select),
§3 (Action.isSelected).

**Questions:**
- Q4.1: What about the 112 unselected `Action`s? §4.4 says "they remain in the Source — they
  can be added later". Are they kept in the DB forever? Removed on
  re-import? The spec is silent.
- Q4.2: What if two endpoints have the same `(method, path)` via
  different `servers`? §4.2 mentions dedup for LLM extraction, but §4.1 doesn't mention
  it for OpenAPI. GAP.

#### Step 5: Marko builds a dashboard and looks at the `oneOf` schema

Drops a card for `POST /charges`. Its response has `oneOf: [Success, Error]`
with discriminator `status`.

**Primitives:** §4.5 (form rendering, `array`/`object`/`oneOf` via "generic
JSON editor"), §10 (risk #3).

**Questions:**
- Q5.1: §4.5 describes `string/number/boolean/array/object/binary`, but **not**
  `oneOf`/`anyOf`/`allOf`. §10 "smart fallbacks (generic
  JSON editor)" — what exactly does that fallback look like? UX not described. GAP.
- Q5.2: The card has the `request_body` field as `oneOf`. How does the form show this —
  variant selector + dynamic render? Or fallback right away? GAP.

#### Step 6: Marko executes the request, response is an array of objects

Gets 200 OK with an array of `Charge`. §4.5 says to automatically render as
a table.

**Primitives:** §4.5 (auto-detect: array → table), §4.6 (execution),
§5 (latency, audit log).

**Questions:**
- Q6.1: §4.6 says "the browser sends `{card_id, form_values}` to the CORE backend.
  The backend finds the Action, merges values… invokes the upstream API." This is a
  **KEY CONTRADICTION** with §6: native macOS has no "browser" and no "CORE backend",
  everything is in one process. CONFLICT (BLOCKING).
- Q6.2: "Per-source rate limiting" (§4.6) — how is it implemented in a native
  app? Local throttle? The spec is silent.
- Q6.3: What if the response is gzip / chunked / streaming (SSE)? §4.5
  assumes JSON tree or table. Streaming and binary downloads — GAP.

### Spec Coverage Matrix

| Spec section | Steps | Coverage |
|---|---|---|
| §1.1 flow | 1 | OK |
| §3 Domain | 1,4 | OK |
| §4.1 OpenAPI | 2,3 | External `$ref`, error states, parser choice — gaps |
| §4.3 Auth | 3 | env/KMS vs Keychain conflict |
| §4.4 Selection | 4 | What about unselected; duplicate (method,path) |
| §4.5 Cards | 5,6 | `oneOf` UX gap; binary/streaming gap |
| §4.6 Execution | 6 | **Native vs server-proxy CONFLICT (blocking)** |
| §4.7 App auth | 1 | Web concepts in native — conflict; signup — gap |
| §6 Architecture | 1,6 | conflicts with §4.6, §4.7, §4.3 |

### Gap Detection Q-Numbers

Q1.1, Q1.2, Q1.3, Q2.1, Q2.2, Q2.3, Q3.1, Q3.2, Q4.1, Q4.2, Q5.1, Q5.2,
Q6.1, Q6.2, Q6.3.

---

## VT-2 — Olena, integrator, unstructured HTML + OAuth 2.0 + low-end Mac

### Persona

**Olena** — integrator at a consulting firm, just transitioning from Postman. Doesn't
write code regularly. Works with documentation from three SaaS providers,
two of which only have HTML docs (no Swagger). Pragmatic, willing to
pay for tokens, but not willing to spend hours debugging.

### Environment

- **Client:** MacBook Air M1 (8 GB RAM), macOS 14, slow home WiFi.
- **Upstream API:** marketing service with HTML documentation portal
  (~30 pages), auth via **OAuth 2.0 authorization code**.
- **AI:** OpenAI GPT-4o, key in Olena's possession.
- **Other:** simultaneously testing two other Sources, one of which has 60 pages
  of Markdown documentation.

### Goal

> "I want to plug in three APIs in a day via their text documentation,
> so the manager can click buttons instead of Postman."

### Scenario Steps

#### Step 1: Olena configures the AI provider

Opens Settings, picks `openai`, pastes the key.

**Primitives:** §4.9 (AI provider selection), §8 (`AISettings`,
`@Attribute(.ephemeral) apiKey`, link to Keychain).

**Questions:**
- Q1.1: §4.9 mentions "OpenAI, Anthropic, Ollama, LMStudio". What is the
  list of **mandatory** MVP providers? AMBIGUITY.
- Q1.2: §8 model `AISettings` has `activeProvider` as a single string —
  meaning only **one** provider is active at a time? What if Olena wants
  one LLM for parsing and another (cheaper) for tests? GAP.
- Q1.3: What if the key is invalid/expired? Is there a connectivity test for the AI provider
  in the spec? Only §4.3 "Test connection" is described for Source-auth, not for AI.
  GAP.

#### Step 2: Olena adds a Source via an HTML portal URL

Pastes the URL `https://docs.partner.com/api/`. CORE loads the page,
SwiftSoup strips nav/footer (§7).

**Primitives:** §4.2 step 1 (URL fetch + crop), §7 (SwiftSoup), §10 (risk
#1 LLM reliability, risk #4 token costs), §5 (latency 30 s for 10K
words).

**Questions:**
- Q2.1: §4.2 says "URL paste (CORE loads the page and crops
  navigation/template elements)". Does it crawl recursively through internal
  links? In typical API documentation endpoints span dozens of pages.
  GAP (BLOCKING for the use case).
- Q2.2: §10 risk #4 suggests "let users select sections for
  extraction" — is this vision or MVP? §4.2 doesn't mention a UI for selecting sections. GAP.
- Q2.3: 8 GB RAM + 4 MB HTML — does §5 anticipate memory/CPU constraints?
  The spec gives latency targets, but not RAM/CPU.

#### Step 3: LLM extracts endpoints (parallel by chunks)

§4.2 step 2: chunking into 3–5K tokens. Step 3: extraction with JSON schema.
Sends 12 chunks, 3 in parallel.

**Primitives:** §4.2 (pipeline 1–4), §10 (risks #1, #4), §4.9 (AI selection).

**Questions:**
- Q3.1: §4.2 doesn't describe a **token budget** per Source or per session. Does Olena
  see how much she has spent? User-set cap? GAP (important for
  risk #4).
- Q3.2: 1 of 12 chunks fails (rate limit, network). What happens to the rest?
  Retry? Half-completed source? §4.2 is silent.
- Q3.3: §4.2 step 4 "candidates that fail schema validation
  are discarded" — are they logged/shown to Olena as "this is what the LLM
  returned but was rejected"? Without it, debugging is hard when recall
  is low. GAP (DEGRADED).

#### Step 4: Review screen — Olena edits 12 of 47 candidates

§4.2 step 5. UI shows a table.

**Primitives:** §4.2 step 5–6, §3 (Action.origin = `llm_extracted`).

**Questions:**
- Q4.1: What can Olena edit? `method`, `path`, `params`, `auth`,
  `request_body schema`? The spec says "edits", but **which fields**? GAP.
- Q4.2: Can Olena add a **new** endpoint manually that the LLM missed?
  §3 has `origin = 'manual'`, but §4 doesn't describe the manual-add UX. GAP.
- Q4.3: Is the original chunk + LLM output preserved for later
  feedback loop (§10 risk #1)? §4.2 doesn't require it, §8 model `Action` has
  no such field. GAP (DEGRADED for future tuning).

#### Step 5: OAuth 2.0 authorization code flow

§4.3 mentions "CORE leads the redirect flow, stores access + refresh tokens,
refreshes them on expiry". Olena clicks "Authorize".

**Primitives:** §4.3 (OAuth), §6 (native), §10 (risk #2 — auth is harder).

**Questions:**
- Q5.1: **BLOCKING.** A native macOS app has no public callback URL.
  Which redirect URI is used? Custom URL scheme (`core://oauth/cb`)?
  Local loopback (`http://127.0.0.1:PORT`)? ASWebAuthenticationSession?
  §4.3 is silent. BLOCKING.
- Q5.2: Is PKCE mandatory? The spec doesn't mention it — for native clients PKCE
  is effectively must-have. GAP.
- Q5.3: How is refresh-token expiration handled (not just access)? The spec
  says "refreshes on expiry", but "refresh-token expired" — re-auth?
  Silent card error? GAP.
- Q5.4: Multiple OAuth scopes — who manages the scope list? Auto from
  `securitySchemes`? Clear for OpenAPI, but for an **LLM-extracted**
  source — how does CORE know the scopes? GAP.

#### Step 6: First card fails with 401 because the token wasn't refreshed

Olena selects an endpoint, executes. Backend returns 401.

**Primitives:** §4.6 (execution), §4.3 (OAuth refresh).

**Questions:**
- Q6.1: Who triggers refresh and when? Before each request if `expires_at`
  is close? Only on 401? Auto-retry after refresh? §4.3 doesn't describe. GAP.
- Q6.2: If refresh fails — UI request for re-auth in the same card? §4.3 silent.
- Q6.3: Audit log (§4.6) — do we write both attempts (401 + retry-200) or only
  the final one? GAP.

#### Step 7: Olena returns the next day — some cards "are missing"

One of the sources was re-parsed by the LLM (on update trigger), 3 endpoints disappeared.

**Primitives:** §10 risk #5 (re-ingest, added/deleted/changed actions), §4.4.

**Questions:**
- Q7.1: §10 says "a re-ingest flow is needed that highlights what changed
  without forcing a fresh selection" — but **§4 has no requirements for the re-ingest
  flow**. This is vision only. CONFLICT (between §10 and §4).
- Q7.2: A card on a deleted endpoint — orphan card? Error? §4.5 and §3 (Card)
  don't describe it. GAP (BLOCKING for UX).

### Spec Coverage Matrix

| Spec section | Steps | Coverage |
|---|---|---|
| §4.2 LLM ingest | 2,3,4,7 | URL crawling, budgets, validation logging — gaps |
| §4.3 Auth (OAuth) | 5,6 | Redirect URI, PKCE, refresh edge cases — **BLOCKING gap** |
| §4.6 Execution | 6 | Refresh trigger, retry semantics — gaps |
| §4.9 AI providers | 1 | One vs many providers, test-connect — gaps |
| §10 risks | 3,7 | Risk #1, #4, #5 referenced from prose, not §4 — conflict |
| §3 Action origin | 4 | `manual` exists in the model without UI support |
| §5 NFR | 2 | RAM/CPU constraints not specified |

### Gap Detection Q-Numbers

Q1.1–Q1.3, Q2.1–Q2.3, Q3.1–Q3.3, Q4.1–Q4.3, Q5.1–Q5.4, Q6.1–Q6.3, Q7.1–Q7.2.

---

## VT-3 — Yuri, QA engineer, Postman + API key, test generation and export

### Persona

**Yuri** — QA engineer. Maintains test charters for 12 services. Wants to replace
manual scrambling in Postman with CORE + translate tests to CI through
generated `curl` scripts.

### Environment

- **Client:** MacBook M3 Pro, macOS 15.
- **Source:** Postman Collection v2.1, 60 requests, exported from a team
  workspace.
- **Auth:** API key in the `X-API-Key` header.
- **Target scenarios:** generate `api_flow.curl`, export to Markdown for the
  team's Confluence page.
- **AI:** Anthropic Claude Sonnet 4.6 (for test and pipeline generation,
  §2.1).

### Goal

> "I import Postman, configure the API key, mark 30 endpoints, hit
> 'Generate tests', click each in CORE to verify, then export
> Markdown for Confluence."

### Scenario Steps

#### Step 1: Import Postman v2.1, file local

§4.1 mentions "Postman Collection v2.0/v2.1, custom Postman JSON parser,
resolution of $refs / variables".

**Primitives:** §4.1, §3 (Source.kind=`postman`), §8 (rawInput, parsedPayload).

**Questions:**
- Q1.1: Postman has `environments` (separate files). Does CORE support
  importing an environment file as a set of variables? §4.1 mentions "resolution of variables",
  but doesn't describe **where** the values come from. GAP.
- Q1.2: Postman pre-request scripts / tests — JS code. §4.1 ignores entirely.
  GAP (DEGRADED — part of the team can't work without them).
- Q1.3: Auth in Postman is stored at collection / folder /
  request level. Does §4.1 map this to Source-level auth? What if different requests have
  different API keys? GAP.

#### Step 2: API-key auth setup

§4.3 — type "API key — header name + value".

**Primitives:** §4.3, §8 (Credentials in Keychain).

**Questions:**
- Q2.1: §4.3 says "the UI shows only the last 4 characters". Can the key be
  **edited** (rotated)? §4 doesn't describe a rotation flow. GAP.
- Q2.2: What about query-param API keys (`?api_key=...`)? §4.3 describes only
  headers. GAP.

#### Step 3: Yuri wants to generate tests and `api_flow.curl`

§2.1 goals: "Generate API tests with the ability to invoke them via
`api_flow.curl`."

**Primitives:** §2.1 (mentioned 3 times: tests, scripts, pipelines), §4.9
(LLM choice), §4.* (none).

**Questions:**
- Q3.1: **BLOCKING.** §2.1 declares test and `api_flow.curl` generation,
  but **§4 has no functional requirements** for it. What is
  `api_flow.curl`? File? CLI tool? Format? The spec is silent. GAP (BLOCKING).
- Q3.2: "Script or pipeline generation (including CRUD pipelines)" —
  what is the output form? Bash? Python? `.har`? GAP (BLOCKING).
- Q3.3: If the AI provider is not configured, is the "Generate tests" button
  disabled? Error? §2.1 + §4.9 are not connected. GAP.

#### Step 4: Test execution

Hypothesis: tests run in CORE or via an external CLI?

**Primitives:** §2.1, §4.6 (execution), §6 (native).

**Questions:**
- Q4.1: Tests are multi-step (login → create → read → delete). §2.1 mentions
  "CRUD pipelines". What runtime — CORE itself or a separate process? §4.6
  describes single cards, not chains. GAP.
- Q4.2: Parameterized tests (data-driven, reading CSV)? The spec is silent.
- Q4.3: Passing values from the response of one step into the input of the next —
  §9 (v2.0) says "Action chaining ... → input of another" as **post-MVP**. But
  tests are inherently chained. CONFLICT between §2.1 (MVP test gen) and §9 (chaining
  in v2.0).

#### Step 5: Export to Markdown and download as `.zip`

§4.8 — list of archive contents.

**Primitives:** §4.8.

**Questions:**
- Q5.1: §4.8 says "authentication method (without secrets)". Yuri imports this
  Markdown into another CORE instance — does he have to set up auth manually
  again? A special import flow? §4.8 doesn't describe an import counterpart.
- Q5.2: How are response examples in Markdown handled — schema or real data from
  history? §4.8 says "response examples" without source. AMBIGUITY.
- Q5.3: Are **generated tests and `api_flow.curl`** included in the export?
  §4.8 doesn't mention. GAP.

#### Step 6: Yuri switches to a Windows machine

(Yuri uses both Mac and Windows on his home PC.)

**Primitives:** §5 (Platforms: macOS first, Windows/Linux in the future),
§6 (Native macOS), §7 (.app, Mac App Store).

**Questions:**
- Q6.1: §5 says "macOS first, Windows/Linux in the future". Is this a declaration
  or a **hard MVP limit**? §6 explicitly does not anticipate cross-platform.
  AMBIGUITY about ordering of work.
- Q6.2: Markdown export is portable — will Yuri get these tests on Windows
  through another runner? §2.1 + §4.8 doesn't describe an external runner. GAP.

### Spec Coverage Matrix

| Spec section | Steps | Coverage |
|---|---|---|
| §4.1 Postman | 1 | Env, scripts, per-request auth — gaps |
| §4.3 Auth API-key | 2 | Rotation, query-param key — gaps |
| §2.1 Test/script gen | 3,4 | **BLOCKING — no §4 requirements** |
| §4.5/§4.6 Execution | 4 | Chains MVP vs v2.0 conflict |
| §4.8 Export | 5 | Examples source, tests inclusion — gaps |
| §5 Platforms | 6 | macOS-first scope ambiguity |

### Gap Detection Q-Numbers

Q1.1–Q1.3, Q2.1–Q2.2, Q3.1–Q3.3, Q4.1–Q4.3, Q5.1–Q5.3, Q6.1–Q6.2.

---

## VT-4 — Ivanna, returning user, regression: spec updated + audit + cleanup

### Persona

**Ivanna** — DevOps lead, has been using CORE for 4 months. She has 6 Sources,
3 dashboards, ~85 cards. Today two partner APIs updated their specifications, her
OAuth tokens for one have expired, and disk space on her laptop is running out.

### Environment

- **Client:** MacBook M2, macOS 15, full disk (8 GB free).
- **State:** local DB ~120 MB, audit log ~600 MB (overgrown).
- **Network:** train WiFi, intermittent.

### Goal

> "I want to update the specifications of two sources without losing dashboards, check
> the audit for the week, and clean old logs. Preferably without breaking anything."

### Scenario Steps

#### Step 1: CORE starts, notices a stale OAuth session

Ivanna opens the app. One Source flags status "auth expired".

**Primitives:** §4.3 OAuth, §10 risk #5.

**Questions:**
- Q1.1: §4.3 doesn't describe a **UI indicator** of credential status per Source. How is
  "expired" shown visually? GAP.
- Q1.2: Card behavior on expired auth — disabled? Show warning
  on click? §4.5 (a card has "an indicator of last-run status"),
  but `auth-status` ≠ last-run-status. GAP.

#### Step 2: Ivanna clicks "Refresh spec" on a Source

§10 risk #5 suggests a re-ingest flow with a diff view.

**Primitives:** §9 v1.1 ("spec update with diff view"), §10 risk #5.

**Questions:**
- Q2.1: **CONFLICT in roadmap.** §9 puts "spec update with
  diff view" in v1.1 (after MVP). But §10 says re-ingest **is required**, and
  Ivanna is 4 months into CORE — that's already v1.x by chronology. The spec doesn't define
  behavior **before** v1.1. GAP (BLOCKING for returning-user MVP).
- Q2.2: Ivanna's local Action ID for unrenamed/renamed endpoints —
  is it stable? If upstream added an operationId, but CORE imported earlier
  without — do we match by `(method, path)`? GAP.

#### Step 3: 2 endpoints have been removed upstream, 5 cards depended on them

**Primitives:** §3 (Card → Action), §4.5, §10 risk #5.

**Questions:**
- Q3.1: A card on a removed Action — what does Ivanna see? Error on click?
  Auto-removal? §3 and §4.5 are silent. GAP (BLOCKING).
- Q3.2: If upstream "renamed" an endpoint (changed `path` but logically
  the same), can CORE substitute the new Action under the old Card? The spec doesn't describe
  the matching strategy. GAP.

#### Step 4: Ivanna reviews the audit log for the week

§4.6 says the audit log is written, §5 says "locally, configurable by the user".

**Primitives:** §4.6, §5, §8 (AuditLog model), §10 risk #8 (PII).

**Questions:**
- Q4.1: The spec **does not describe** a UI for viewing the audit log. §8 gives a model, §4.6
  writes it, but **is there a screen**? GAP (DEGRADED).
- Q4.2: Filter audit by Source / Action / period? §4 says nothing. GAP.
- Q4.3: §10 risk #8: payload logging "optional per Source". §4.6 says
  "payload disabled by default". CONFLICT with §10 — there it's a per-Source
  toggle, here it's one global setting. AMBIGUITY.

#### Step 5: Disk space — Ivanna wants to clean old audit logs

**Primitives:** §5 ("locally, configurable by the user"), §10 risk #8.

**Questions:**
- Q5.1: Who defines **retention**? The spec says "configurable by the user"
  — where is the UI? GAP.
- Q5.2: Audit export before deletion (compliance)? The spec is silent.
- Q5.3: What if disk is full during logging — silent drop, card error,
  rotation? GAP (BLOCKING for long-term use).

#### Step 6: Ivanna wants to delete a Source completely

(One partner ended the contract.)

**Primitives:** §3 (Source has many Actions, Actions reference Cards).

**Questions:**
- Q6.1: The spec **does not describe** Source deletion at all. Cascade to Actions,
  Cards, audit-log entries, credentials in Keychain? GAP (BLOCKING).
- Q6.2: Project deletion? Same question. GAP.
- Q6.3: What happens to expired OAuth tokens after Source deletion —
  revoke on upstream? The spec is silent.

#### Step 7: Ivanna closes the app — backup?

**Primitives:** §5, §6, §7 (SwiftData / SQLite, Keychain).

**Questions:**
- Q7.1: The spec **does not mention** backup/restore of local data. If the Mac dies —
  will Ivanna lose 4 months of configuration? GAP (BLOCKING for prosumer).
- Q7.2: §4.8 export to Markdown — that's only documentation, not a **complete
  configuration** (no card layout data in an importable form). GAP.

### Spec Coverage Matrix

| Spec section | Steps | Coverage |
|---|---|---|
| §4.3 Auth (OAuth refresh) | 1 | UI status, expired flow — gaps |
| §9 Roadmap re-ingest | 2 | v1.1 vs returning-user MVP — conflict |
| §3/§4.5 Card lifecycle | 3 | Orphan card behavior — **BLOCKING gap** |
| §4.6 Audit | 4,5 | UI, filter, retention, disk-full — gaps |
| §10 risk #8 | 4 | per-Source vs global payload toggle — conflict |
| §3 Source/Project | 6 | Deletion cascade — **BLOCKING gap** |
| §8 Data model | 7 | Backup/restore — **BLOCKING gap** |

### Gap Detection Q-Numbers

Q1.1–Q1.2, Q2.1–Q2.2, Q3.1–Q3.2, Q4.1–Q4.3, Q5.1–Q5.3, Q6.1–Q6.3, Q7.1–Q7.2.

---

## Cross-Test Gap Aggregation

### BLOCKING (specs cannot answer; impl impossible)

| ID | Gap | Affected | Recommended fix |
|---|---|---|---|
| **G-B1** | §4.6 describes "browser → backend proxy", §6 describes a native macOS app in a single process. The entire execution section is written for a different architecture. | VT-1 Q6.1, VT-2 Q6.* | Rewrite §4.6 for native: `URLSession` call from UI thread / actor; remove "browser/proxy/CORS" mentions. |
| **G-B2** | §4.7 applies web-auth concepts (cookies, CSRF, rate-limit IP) to a native app. | VT-1 Q1.2 | Replace with a native flow: per-installation account, Keychain-bound, no cookie. Describe first-run signup. |
| **G-B3** | §4.3 says "AES-256-GCM, key from env or KMS"; §6/§7 say Keychain. | VT-1 Q3.1 | Unify: everything via Keychain. AES-GCM only for local fields outside Keychain (if any). |
| **G-B4** | OAuth 2.0 in native: redirect URI, PKCE, refresh-token expiry — nothing specified. | VT-2 Q5.1–Q5.4, VT-4 Q1.* | Add to §4.3 a separate sub-section "OAuth in native": custom URL scheme or loopback, mandatory PKCE, refresh policy, re-auth UX. |
| **G-B5** | §2.1 declares generation of tests / `api_flow.curl` / CRUD pipelines, but §4 has no functional requirements. | VT-3 Q3.1–Q3.3 | Add §4.10 "Test & pipeline generation": input (selected actions), output (format, on disk), runtime, AI dependency. |
| **G-B6** | Behavior of orphan cards (Action removed / re-import) is not defined. | VT-2 Q7.2, VT-4 Q3.1, Q3.2 | Add to §4.5: card orphan-state UI; matching on re-ingest by operationId, fallback to `(method, path)`. |
| **G-B7** | Source/Project deletion with cascade is not described. | VT-4 Q6.* | Add to §3/§4: lifecycle (create/update/delete), cascade rules, Keychain cleanup. |
| **G-B8** | Backup/restore of local state is not anticipated; §4.8 (Markdown) is not equivalent. | VT-4 Q7.* | Add to §4: full project export/import (DB+config), without secrets by default. |
| **G-B9** | Re-ingest flow (diff, control over added/deleted/changed) is only in §10 risk, missing in §4 and MVP. | VT-2 Q7.1, VT-4 Q2.1 | Move as §4.x (MVP-critical for returning users) or explicitly drop in MVP with a UX fallback. |
| **G-B10** | URL crawling for HTML doc sources: single page or multi-page recursion? | VT-2 Q2.1 | Add to §4.2: scope crawling (single page / sitemap-based / depth=N), UX confirmation. |
| **G-B11** | Disk-full / log retention / behavior under storage pressure — no policy. | VT-4 Q5.* | Add to §4.6: rotation, max-size, user-configurable retention, behavior on full disk. |

### DEGRADED (spec silent, workaround possible)

| ID | Gap | Affected | Workaround until specced |
|---|---|---|---|
| **G-D1** | `oneOf`/`anyOf`/`allOf`/`discriminator` UX in forms not described. | VT-1 Q5.1, Q5.2 | "General JSON editor" fallback (from §10) — explicit UX specification needed. |
| **G-D2** | External `$ref` in OpenAPI (other file/URL) — support not defined. | VT-1 Q2.1 | Document in UI: only embedded / inlined `$ref`. |
| **G-D3** | Dedup `(method, path)` for OpenAPI (described for LLM). | VT-1 Q4.2 | The spec must confirm dedup uniformly. |
| **G-D4** | LLM token costs per Source / session not monitored. | VT-2 Q3.1 | Add to §4.2 + §4.9: budgeting, telemetry, user cap. |
| **G-D5** | LLM extraction: failed candidates not shown; chunk failures not retried. | VT-2 Q3.2, Q3.3 | Add to §4.2: retry policy, "rejected candidates" debug view. |
| **G-D6** | Manual add Action in LLM flow — model exists, UI flow does not. | VT-2 Q4.* | Add to §4.2 step 5: "Add manually" affordance. |
| **G-D7** | OAuth refresh trigger and behaviors on refresh fail. | VT-2 Q6.1, Q6.2, VT-4 Q1.* | Add to §4.3: pre-refresh by exp, on-401 retry semantics, re-auth UX. |
| **G-D8** | Postman environments / scripts / per-request auth not covered. | VT-3 Q1.* | Add to §4.1: "what we ignore from Postman" in MVP, with rationale. |
| **G-D9** | API-key rotation flow (edit credential) not described. | VT-3 Q2.1 | Add to §4.3: rotate flow, with mandatory test-connection. |
| **G-D10** | Query-param API keys (`?api_key=...`) not described as a type. | VT-3 Q2.2 | Add another auth variant to §4.3. |
| **G-D11** | AI provider test-connect and fallback when not configured. | VT-2 Q1.3, VT-3 Q3.3 | Add to §4.9: validate-key, per-feature gating. |
| **G-D12** | One vs multiple AI providers simultaneously. | VT-2 Q1.2 | §8 model + §4.9 to clarify. |
| **G-D13** | Audit-log UI (view, filters, export) not described. | VT-4 Q4.* | Add to §4.6: log-view section. |
| **G-D14** | Per-Source rate limiting in native (§4.6). | VT-1 Q6.2 | Replace with a client-side throttle in §4.6. |
| **G-D15** | Streaming/SSE/binary responses in cards. | VT-1 Q6.3 | Add to §4.5: response handling matrix. |

### COSMETIC

| ID | Gap | Affected |
|---|---|---|
| **G-C1** | UI indicator of auth-status per Source (separate from last-run). | VT-4 Q1.1 |
| **G-C2** | RAM/CPU non-functional targets (in addition to latency in §5). | VT-2 Q2.3 |
| **G-C3** | Test connection: manual endpoint selection vs auto-detection — strategy ambiguous. | VT-1 Q3.2 |
| **G-C4** | Examples in Markdown export: schema vs live data. | VT-3 Q5.2 |
| **G-C5** | Failure-states UI for OpenAPI import (parser error). | VT-1 Q2.3 |
| **G-C6** | Choice between Swift OpenAPI Generator vs third-party Swift packages. | VT-1 Q2.2 |

---

## Spec Coverage Heatmap (union across VT-1..VT-4)

| Spec section | Hit by | Notes |
|---|---|---|
| §1.1 Flow | VT-1 | OK |
| §2.1 Goals | VT-3 | Test/pipeline gen — gap |
| §2.2 Non-goals | — | **Not covered** by any scenario. Consider: scheduler? CRUD pipeline edge cases? |
| §3 Domain | VT-1, VT-3, VT-4 | Lifecycle (delete, cascade) — gap |
| §4.1 OpenAPI/Postman | VT-1, VT-3 | OK with gaps |
| §4.2 LLM ingest | VT-2 | Critical gaps |
| §4.3 Auth | VT-1, VT-2, VT-3, VT-4 | OAuth — blocking; rotation — gap |
| §4.4 Selection | VT-1 | Only superficially |
| §4.5 Cards | VT-1, VT-2, VT-4 | Polymorphic, orphan, streaming — gaps |
| §4.6 Execution | VT-1, VT-2, VT-4 | **§ rewrite**: native, no proxy |
| §4.7 App auth | VT-1 | **§ rewrite** for native |
| §4.8 Export Markdown | VT-3 | OK with gaps |
| §4.9 AI provider | VT-2, VT-3 | Multi-provider, validation — gaps |
| §5 NFR | VT-1, VT-2, VT-3, VT-4 | Web-deployment line conflicts with §6 (`.dmg/.app (Electron/Tauri)`) |
| §6 Architecture | VT-1, VT-2 | Align with §4.6, §4.7 |
| §7 Tech stack | VT-1 | Mention of `Electron/Tauri` in §5 vs SwiftUI in §7 — CONFLICT |
| §8 Data model | VT-1, VT-2, VT-4 | Backup, retention — gaps |
| §9 Roadmap | VT-3, VT-4 | Chaining MVP vs v2.0 conflict; re-ingest in v1.1 vs §10-essential |
| §10 Risks | VT-2, VT-4 | Risks without requirements in §4 — recurring problem |
| §11 Assumptions | — | **Not covered**. Verify the scope assumption "Jira/ClickUp/Sheets — example". |

**Untested specs:** §2.2 (non-goals) and §11 (assumptions) — worth checking separately whether they have operational impact.

---

## Cross-Cutting Patterns in detected gaps

1. **The web→native architectural drift is unfinished.** §4.6 (proxy), §4.7
   (cookies/CSRF), §4.3 (env/KMS), §5 (`Electron/Tauri`) are leftovers from
   the previous edition. This is the source of **5 of 11 BLOCKING issues**.
   **Recommendation:** one editorial pass focused on
   "native vs web". This is the fastest action with the biggest effect.

2. **§2.1 declares features that aren't in §4.** Tests / pipelines /
   CRUD — three features without requirements. Either move them to §4.x or remove
   them from §2.1 for MVP.

3. **§10 risks contain requirements that aren't duplicated in §4.** Re-ingest,
   feedback loop, payload logging per-Source. All of this has
   functional consequences. Recommendation: split §10 into "risks"
   (probability × impact + mitigation) and "necessary requirements arising
   from risks" (move to §4).

4. **Entity lifecycle.** None of create / read / update / delete is
   described for Project, Source, Action beyond the initial import. This is a separate
   §4.x section "Resource lifecycle".

5. **Returning-user UX is not specified at all.** §1.1 describes
   the first-run path. Second, third, n-th opening of the app — silence. Spec
   refresh, expired auth, deletion, backup, audit retention — all
   in gaps.

---

## Recommended Spec Changes (priority order)

| Prio | Section | Change |
|---|---|---|
| P0 | §4.6, §4.7 | Rewrite for native macOS (no proxy/cookies/CSRF). |
| P0 | §5 | Remove "Electron/Tauri", align with §6/§7. |
| P0 | §4.3 | OAuth-in-native sub-section (PKCE, redirect URI, refresh policy). |
| P0 | §4 (new §4.10) | Test & pipeline generation: input, output, runtime, AI dep. |
| P0 | §4.5/§3 | Orphan-card semantics + Source/Project lifecycle (delete, cascade). |
| P0 | §4 (new §4.11) | Re-ingest flow for MVP returning user (minimum: detect changes, reassign cards). |
| P1 | §4.2 | URL crawling scope; token budget; chunk-fail retry; rejected-candidates view. |
| P1 | §4.6 | Audit UI, retention, disk-full policy. |
| P1 | §4.9 | Multi-provider, test-connect, gating without AI. |
| P1 | §4 (new §4.12) | Backup/restore of local state. |
| P2 | §4.5 | Polymorphic schemas (`oneOf`/`anyOf`) UX matrix. |
| P2 | §4.5 | Streaming/binary response handling. |
| P2 | §4.3 | API key rotation; query-param key. |
| P2 | §4.1 | Postman environments/scripts/per-request auth — explicitly in/out of MVP. |
| P3 | §10 vs §4 | Move risk-derived requirements into §4; leave only probability × impact in §10. |

---

## Verdict

The spec **is not ready for MVP implementation as written**. 11 BLOCKING gaps,
5 of which are consequences of an unfinished architecture transition from web to native.
I recommend a **repeat vibe-test in 1 week** after P0 fixes —
likely it will reveal far fewer blockers and allow implementation
planning to begin.

**The biggest lever:** one editor pass through §4.3, §4.6, §4.7, §5
eliminates the architectural drift and unblocks 5 of 11 blockers in half a day.
