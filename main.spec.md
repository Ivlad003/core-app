# CORE — Project Specification

> **Status:** Draft v0.3
> **Owner:** TBD
> **Last updated:** May 2026 (synthesized after vibe-test review; see `vibe-test-report.md`)

---

## 1. Overview

**CORE** turns REST API documentation into a curated control panel of cards.

The input is whatever the user has — a Swagger/OpenAPI URL, an uploaded specification file, or unstructured documentation in Markdown / plain text / HTML format pulled from a vendor's developer portal. CORE parses it (using an LLM when the documentation is unstructured), extracts endpoints, and lets the user **choose which ones to place on the dashboard**. Each selected endpoint becomes a **card**: a typed form, an execute button, and a result panel.

Authorization should be detected automatically when the source is connected; afterwards, the corresponding form (a login form or an api_key submission form) is generated, so cards are immediately ready to use.

### 1.1 Main flow

```
1. First launch              →  Welcome window: New / Import / Sample (§4.7+)
2. Add Source                →  Swagger URL OR text documentation OR Postman JSON (§4.1, §4.2)
3. CORE extracts             →  list of detected endpoints + detected auth schemes
4. Configure auth            →  API key / OAuth / basic / bearer / custom (§4.3)
5. Pick endpoints            →  checkboxes on the ones to expose (§4.4)
6. Lay out the dashboard     →  drag cards, save (§4.5)
7. Use it                    →  fill in forms, execute, view responses (§4.6)
8. Maintenance               →  re-ingest (§4.12), audit (§4.6+), backup (§4.10)
```

### 1.2 Example scenarios (not built-in features)

- A custom enterprise API → an instant internal admin panel.
- Jira + ClickUp + Google Sheets, combined on **a single dashboard** as separate cards (each is its own Source).
- DevOps action panel: trigger CI builds, restart services, query metrics — all in one place.
- QA: import Postman, generate `*.curl` tests and CRUD pipelines via AI (§4.14), run them through `core-cli`.

---

## 2. Goals and non-goals

### 2.1 Goals (MVP)

- Build an admin panel as a desktop application for local use.
- Import **OpenAPI 3.x** or **Postman Collection** documentation from a URL or an uploaded file (§4.1).
- Import **unstructured text / Markdown / HTML** API documentation through LLM extraction (with a choice of AI/Agent provider) (§4.2, §4.13).
- Detect (or manually configure) the **auth scheme** for each Source: API key (header or query), bearer, basic, OAuth 2.0 with PKCE, custom headers (§4.3).
- Show the extracted endpoints; let the user pick the ones **that will become dashboard cards** (§4.4).
- Render **forms** driven by JSON Schema inside cards (§4.5).
- Execute requests **directly through native `URLSession`** (no proxy server, no browser, no CORS issues) (§4.6).
- Encrypted credential storage per Source (Apple Keychain) (§4.3, §5).
- **First launch** with a local account signup (display name + optional email) and optional app protection via Touch ID or passcode (§4.7).
- **Entity lifecycle** (CRUD + cascade) for Project / Source / Action / Card (§4.11).
- **Re-ingest with diff view** — spec updates with controlled change acceptance (§4.12).
- **Audit log** with a UI for browsing, filtering, exporting, and configurable retention (§4.6+).
- **Auto-save** + explicit save (⌘S) + crash recovery + daily snapshot points (§4.10).
- API test generation (`*.curl`) and CRUD pipelines (`*.sh`, `*.json`) for execution via `core-cli` or `bash` (§4.14).
- Project configuration export in Markdown format (documentation for Confluence/git) (§4.8).

### 2.2 Non-goals (MVP)

- No drag-to-build form builder — forms are generated, not crafted by hand.
- No GraphQL or gRPC support.
- No built-in scheduler (cron jobs) — automation runs through generated external scripts/pipelines.
- No SSO/SAML for app login.
- No multi-user collaboration on a single Project (deferred to v2).
- Built-in connectors for Jira / ClickUp / Sheets are **not implemented separately** — they are ordinary Sources whose documentation CORE can fetch. The MVP has no dedicated UI for task aggregation.
- **No full `.corebundle` import/export** (moved to v1.1; in MVP — only auto-save + snapshots, see §4.10).
- Multi-account on a single macOS user (one CORE account = one macOS user).
- Cross-platform (Windows/Linux) — on the roadmap, not in MVP.

---

## 3. Domain model

| Entity | Description |
|---|---|
| **User** | A local account tied to the macOS user via Keychain. Owns Projects. One CORE account = one macOS user in MVP. |
| **Project** | A workspace. Holds Sources and Dashboards. Supports lifecycle: create/rename/duplicate/archive/delete (§4.11). |
| **Source** | An imported API. `kind: openapi | postman | text_doc`. Has its own credentials. Supports refresh-spec (re-ingest), disconnect, delete. |
| **Action** | A single endpoint extracted from a Source. May be `selected` (on the dashboard) or not. May be `isDeprecated` (soft-delete for 30 days). `origin: openapi | postman | llm_extracted | manual`. |
| **Card** | An Action placed on a Dashboard, plus configuration (default values, display name). May have an `orphan` state (Action deleted) — see §4.5+. |
| **Dashboard** | A grid of cards. A single Project may have several dashboards. |
| **Credential** | An encrypted set of secrets bound to a Source. Stored **exclusively** in the Apple Keychain (§4.3). |
| **AISettings** | Settings for AI providers (potentially several active, with per-feature override). |
| **AuditLog** | A separate SQLite store per Project. Configurable retention by size and time. Per-Source `log_payloads` toggle. |
| **GeneratedArtifact** | A generated test or pipeline (`*.curl`, `*.sh`, `*.json`). Bound to a Project. |

---

## 4. Functional requirements

### 4.1 Source import — structured (OpenAPI / Postman)

- Accept a URL or an uploaded `.json` / `.yaml` file. OpenAPI 3.0 and 3.1, or Postman Collection v2.0/v2.1.
- Parsing through **Swift OpenAPI Generator** (for OpenAPI) or a custom Postman JSON parser.
- **Internal `$ref`** resolution is mandatory. External `$ref` (another file/URL) is **not supported in MVP** — the user gets a warning recommending inline resolution before import.
- Auth schemes are pulled directly from `components.securitySchemes`.
- Postman: `auth` is supported at the collection and request levels; `environments` are imported optionally as a set of default values; `pre-request scripts` and `tests` **are not executed** (warning in the import report).
- `(method, path)` deduplication is mandatory — identical operations from different `servers` are merged into a single Action with `serverVariants[]`.
- Error states: invalid JSON/YAML, parser crash, unsupported OpenAPI version → a "Failed to import" screen showing the raw error and "Try again" / "Import as text (via LLM)" buttons.
- Result — a normalized internal `Action[]`.

### 4.2 Source import — unstructured (text / Markdown / HTML)

This is the key differentiating feature and the riskiest part of the system.

**Pipeline:**

1. **Acquisition** — three options:
   - paste raw text;
   - paste a URL — the crawl mode is chosen by the user (§4.13: single page / sitemap-driven / breadth-first);
   - upload a file.
2. **Cleanup** — for HTML: SwiftSoup strips nav/footer/header/script/style. For Markdown — no changes.
3. **Splitting** — partition into sections of roughly 3–5K tokens while preserving headings.
4. **Pre-prompt secret-scrub** (OWASP LLM01:2025 mitigation): before sending a chunk to the LLM, a regex pipeline masks secrets that may have ended up in the copied text:
   - Bearer tokens: `bearer\s+[A-Za-z0-9._-]{20,}`
   - API keys in headers: `(api[_-]?key|x-api-key|x-auth-token)['"\s:=]+([A-Za-z0-9._-]{16,})`
   - AWS keys: `AKIA[0-9A-Z]{16}` + secret access keys (40-byte base64)
   - JWT: `eyJ[A-Za-z0-9._-]+\.[A-Za-z0-9._-]+\.[A-Za-z0-9._-]+`
   - Private keys: `-----BEGIN (RSA |EC |OPENSSH )?PRIVATE KEY-----` blocks

   Replaced with placeholders `<REDACTED:bearer>`, `<REDACTED:apikey>`, etc. The list of regexes is opt-out in `Settings → Privacy → LLM redaction`. The audit log records the SHA-256 hash of the chunk before and after the scrub for verification, but never the content itself.

5. **HTML normalization** (for HTML sources): SwiftSoup is configured with `Whitelist.relaxed()` PLUS removal of `<!-- ... -->` comments (which can contain internal-only data), `<noscript>` blocks, `data-*` attributes, and inline `style=""`. `<script>`/`<style>` blocks are removed entirely.

6. **Extraction** — for each section the LLM is given a request with a strict JSON schema:
   ```json
   {
     "method": "POST",
     "path": "/v1/users",
     "summary": "Create a user",
     "params": [{ "in": "query", "name": "...", "type": "string", "required": true }],
     "request_body": { "schema": { ... } },
     "auth": "bearer | api_key | basic | oauth2 | none"
   }
   ```
7. **Validation + provenance** — candidates that fail schema validation are dropped. Deduplication by `(method, path)`. Rejected candidates are kept in a "rejected" view for diagnostics. Each accepted candidate has a `sourceSpan: {chunkId, startOffset, endOffset, exactSubstring}` field — the raw text fragment the LLM used for extraction. If the LLM cannot point to an exact substring in the chunk (a hallucination signal), the candidate is flagged `low_confidence` with a red badge in the review screen.
6. **Retry** — failed chunks (rate limit, network) are retried up to 3 times with exponential backoff. Other chunks continue in parallel.
7. **Token budgeting** — before kicking off, a preview is shown with a token estimate and dollar cost (§4.13). Per-Source and per-session limits are configured in §4.9.
8. **Review screen** — extracted actions are shown to the user. The user **confirms, edits (all fields: method/path/summary/params/auth/request_body), adds manually, or rejects** each one before saving. The extraction is a *draft*, not a final answer.
9. **Original storage** — for a future feedback loop, CORE saves `(chunk_text, llm_output, user_edits)` in the local database (optional, opt-in).
10. **Persist** — confirmed actions land in the same `actions` table as OpenAPI actions, with `origin = 'llm_extracted'`.

The outputs of both import paths are identical from §4.3 onward.

### 4.3 Authentication setup

After import, before the user starts building the dashboard, they configure auth for the Source. All secrets live in **Apple Keychain Services**; the SwiftData model contains only a `keychainItemRef` (UUID) and audit metadata, never the values themselves.

**Supported schemes:**

- **API key — in header**: a `headerName` + `value` pair (e.g., `X-API-Key: …`, `Authorization: ApiKey …`).
- **API key — in query parameter**: a `paramName` + `value` pair (e.g., `?api_key=…`). CORE encodes the value automatically (`URLComponents.queryItems`); the key never leaks into URL logs.
- **Basic auth** — `username` + `password`, encoded as `Authorization: Basic <base64>` at request time.
- **Bearer token** — a static token in the `Authorization: Bearer …` header.
- **OAuth 2.0 Authorization Code + PKCE** — see the subsection below.
- **Custom headers** — arbitrary `key/value` pairs (an escape hatch for non-standard schemes).

**Secret storage (Keychain):**

- Class: `kSecClassGenericPassword`.
- Access group: `<TEAM_ID>.com.core.shared`.
- Accessibility attribute: `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` — the secret never leaves the device via iCloud Keychain.
- `kSecAttrService` = `com.core.credential`, `kSecAttrAccount` = `credential:<credential-uuid>`.
- No credential field is ever serialized to SwiftData, OSLog, or Markdown export. Before being written to `os.Logger`, the value is replaced with the mask `••••<last4>`.
- The UI only shows **the last 4 characters** of the value (for OAuth — the last 4 of the access token; for basic — the full `username` plus a masked password).

**OAuth 2.0 in a native app:**

- Flow: **Authorization Code with PKCE (S256, mandatory)**. The `code_verifier` is 64 bytes from `SecRandomCopyBytes`; `code_challenge` = `BASE64URL(SHA256(verifier))`. Implicit flow is forbidden.
- The authorization step runs through **`ASWebAuthenticationSession`** (`AuthenticationServices.framework`) with `prefersEphemeralWebBrowserSession = true` by default, to avoid cookie reuse between Sources.
- The callback redirect URI uses a two-tier strategy for **anti-hijacking** (§G-P3 from research):
  1. **Primary — Universal Links**: `https://core.app/oauth/callback/<source-id>` with the `apple-app-site-association` file hosted at core.app. Universal Links cannot be hijacked by another app (Apple signs the association).
  2. **Fallback — custom URL scheme** `core://oauth/callback/<source-id>` only when Universal Links are unavailable (offline imports, edge cases). The scheme is registered in `Info.plist` (`CFBundleURLTypes`); CORE subscribes to `onOpenURL` in the top-level `App` and routes the callback to the OAuth coordinator actor by `<source-id>`.

  When handling the callback the following checks are **mandatory**: (a) `state` is present and matches the one CORE stored in Keychain during the `authorize` step; (b) a `code_verifier` for that `state` exists in Keychain (otherwise it's a sign of hijacking or a stale callback from another app). Mismatch → alert "⚠ Suspected authorization interception — possibly another app registered `core://`" with a "Cancel" button and an audit log entry.
- `state` — 32 bytes from `SecRandomCopyBytes`; a `state` mismatch ⇒ aborts the session with error `oauth.state_mismatch` **+ cleanup**: `SecItemDelete` for all partial Keychain entries from this OAuth session (`code_verifier`, intermediate token-exchange artifacts) so no orphan secrets remain. Same applies on `state_mismatch`, `invalid_grant`, or user cancellation in `ASWebAuthenticationSession`.
- Tokens (`access_token`, `refresh_token`, `expires_at`, `scope`, `token_type`) are stored as a single JSON blob in Keychain under one `keychainItemRef`.

- **Per-Source refresh mutex (race-condition protection):** all refresh operations for a single Source-Credential are serialized through `actor OAuthCoordinator` (Swift Concurrency). If 5 cards from one Source kick off simultaneously with an expired token — only the first performs the refresh; the other 4 await the same refresh task via `AsyncStream` broadcast and get the freshly-obtained access token. Without this, on IdPs with refresh-token rotation (Microsoft Entra, Auth0 token rotation) 4 of 5 requests would receive `invalid_grant` (research: n8n#1695, MSAL#970).

- **Refresh-rotation atomicity:** if `refresh_token_response` includes a new `refresh_token` (rotation per RFC 6749 §10.4), CORE first writes the new token to Keychain via `SecItemUpdate`, then uses it on subsequent requests. If the Keychain write fails, the old refresh token remains valid (the operation is idempotent). CORE NEVER deletes the old refresh token until the new one is confirmed written and in use (research: MSAL#588).

- **Wake-from-sleep handler:** CORE subscribes to `NSWorkspace.willSleepNotification` and `NSWorkspace.didWakeNotification`. On `didWakeNotification`, all OAuth Sources check `expires_at`; if `expires_at - now < 5 minutes`, a proactive background refresh is performed before the user attempts to click "Execute". Without this, the first click after the Mac wakes up gets a 401 and added latency from a reactive retry.
- **Token refresh strategy:**
  1. **Proactive** — before each card request, `OAuthCoordinator` checks `expires_at - now`; if ≤ 30 seconds remain, a `refresh_token` grant runs before the main request.
  2. **Reactive** — if the upstream returns `401 Unauthorized` **OR `403 Forbidden` with a body matching `invalid_token|token_expired|expired_token`** (regex over JSON `error`/`error_description` fields OR plain-text body) despite the proactive check, CORE performs **exactly one** automatic refresh + retry. A second consecutive 401/403 ⇒ error `oauth.refresh_failed`, the card transitions to `auth_required` state.
  3. **Refresh token expiry** (`invalid_grant` from the IdP) — the Source is flagged with status `auth_expired`, its cards are temporarily blocked, a "Reauthorize" badge appears in the card header; clicking it opens a re-auth modal with the same `ASWebAuthenticationSession` flow.
- Scopes are taken from `components.securitySchemes.flows.authorizationCode.scopes` for OpenAPI Sources; for LLM-extracted Sources they are entered by the user in the OAuth configuration form.

**Test connection (optional but recommended):**

- CORE automatically picks the first idempotent `GET` endpoint **with no required path parameters and no required `query`/`body` parameters**.
- If no such endpoint is found, the user picks one themselves from the Actions list; the choice is stored at the Source level as `testActionId`.
- The request runs through the same pipeline as cards (§4.6), with a 10-second timeout. Result: `2xx` — green ✓; `4xx` — error with the hint "check credentials"; `5xx`/timeout — warning "upstream unavailable, but credentials are valid".

**Rotation flow:**

- In the Credential edit form the value field shows as `••••<last4>` and is **read-only by default**. Clicking "Rotate" unlocks the field and sets a `dirty` flag.
- Saving without a successful `Test connection` is impossible — the `Save` button is disabled until ✓ passes.
- After a successful rotation, the old value in Keychain is overwritten (`SecItemUpdate`), and `last_rotated_at = now` is set on the `Credential` record.

**Per-credential audit (Credential model fields):**

- `created_at: Date` — first save timestamp.
- `last_used_at: Date?` — updated on every successful request (`2xx` or `3xx`).
- `last_rotated_at: Date?` — updated during the rotation flow.
- `last_failed_at: Date?` + `last_failure_reason: String?` — diagnostics for the "Auth status" UI.

**OAuth revocation (upstream):**

On `Source → Disconnect`, `Source → Delete`, `Source → Reauthorize` (when the old refresh token is replaced by a new one), and on a manual `Credential → Revoke`, CORE performs a **best-effort upstream revocation** before the local `SecItemDelete`:

1. If `OAuthMetadata` for the Source has a `revocation_endpoint` (RFC 7009) — POST `token` + `token_type_hint=refresh_token` (twice: for refresh_token, then for access_token).
2. If the upstream returns `2xx` or `404`/`410` (token already invalid) — success.
3. If the upstream returns `5xx` / timeout / network error — write `revocation_failed` with `error_reason` to audit and continue with local cleanup. **Local deletion is not blocked by an upstream failure** — otherwise the user would be stuck with orphan secrets when the upstream is unavailable.
4. UI: on `Disconnect`/`Delete` show inline progress "Revoking upstream tokens…" (3-second timeout); on failure — a non-blocking toast "Tokens revoked locally; upstream revocation failed (logged)" with a link to the audit entry.

The `revocation_endpoint` for OpenAPI Sources is taken from `securitySchemes.oauth2.flows.*.revocationUrl` (OpenAPI 3.1) or from the discovery document `/.well-known/oauth-authorization-server`. For LLM-extracted or custom Sources, the field is edited manually in Source settings.

#### 4.3+ OAuth re-authorization — UX

**Status indicator in the Sources sidebar** — every Source row in the Navigator panel carries a trailing badge:

| State | Icon | Color | Tooltip |
|---|---|---|---|
| Active | `checkmark.circle.fill` | `.green` | "Connection is active" |
| Token expired | `exclamationmark.circle.fill` | `.yellow` | "Session has expired — re-authorization required" |
| Credentials missing | `xmark.circle.fill` | `.red` | "Authorization is not configured" |

**Manual re-authorization**: clicking a row with status "⚠ Auth expired" → a sheet "Session for **{Source}** has expired. Reauthorize?" with "Authorize" (primary, `Return`) and "Cancel" (`Escape`) buttons. Pressing "Authorize" kicks off `ASWebAuthenticationSession`.

**Silent re-authorization during execution**: on a 401 — one automatic silent refresh attempt; on failure — an inline banner in the card "Authorization expired — Reauthorize". Both calls (401 + retry) are logged in the Audit log as separate entries.

### 4.4 Action selection

- After import, the user sees a sorted and filterable list of all extracted actions.
- Filters: method, path prefix, tag (from OpenAPI), free-text search.
- The user ticks the ones they want to surface as cards. Bulk selection is supported.
- Unselected actions stay in the Source — they can be added later (kept in the database forever, never removed on re-ingest).

### 4.5 Dashboard and cards

The dashboard is the product's main surface.

- A 12-column responsive grid. Cards are **draggable** and **resizable**.
- **Lazy-mount:** off-screen cards are kept only as a header+badge in the SwiftUI tree; the form body mounts on `.onAppear` (via `LazyVGrid` + `id`-based identity). Each Card's form state is isolated (its own `@State`/`@Observable`); changes in one card's input **do not retrigger** rendering of its neighbors. Without this, 100+ cards freeze scroll/edit (research: Hoppscotch #3233/#5197, Appsmith #34376, Budibase #4253).
- **Form input debounce:** validation and re-render are debounced 200 ms after the last keypress; final validation runs on blur and submit. The required-field marker is instant.
- **`oneOf`/`anyOf` branch switch:** when the `discriminator` Picker changes, fields from the previous branch are **removed from form state** (not just hidden visually) so hidden values do not leak into the submitted payload (research: Retool #26857). If the form has unsaved input — `NSAlert` "Switching the type will discard data from the previous variant" with Cancel.
- A card is bound to a single Action and contains:
  - **Header:** action name (overridable), method badge, source label, last-run status indicator, auth status indicator (§4.3+).
  - **Form body:** one input per parameter, generated from the JSON schema:
    - `string` → text field (or textarea / date picker / select-from-enum, depending on `format`).
    - `number / integer` → numeric field with min/max/step.
    - `boolean` → toggle.
    - `array` → repeater for objects, tag-input for primitives.
    - `object` → nested fieldset (recursive, with a depth limit).
    - `oneOf` / `anyOf` → variant selector (`Picker`, `discriminator`-driven if available) + dynamic rendering of the chosen variant's form.
    - `allOf` → merged fieldset of all schemas.
    - `binary / file` → file upload via `NSOpenPanel`.
    - **Fallback** for recursive or overly complex schemas — a generic JSON editor with syntax highlighting.
  - **Validation** before submit (required, pattern, min/max length, enum).
  - **Default values** can be saved at the card level.
  - **Execute** button + **Cancel** button (visible while running).
  - **Result panel:** HTTP status, latency, response.
    - Auto-determining: an array of objects with the same keys → table; otherwise a collapsible JSON tree. Raw JSON is always available in a tab.
    - Streaming (SSE / chunked): incremental real-time rendering.
    - Binary responses: metadata (size, content-type, suggested filename) + a "Save as…" button via `NSSavePanel`.
- Multiple dashboards per Project, with names and switching.

#### 4.5+ Orphan cards

**When it happens:** after re-ingest (§4.12) or manual Action deletion, `card.action` no longer exists in the database or has `isDeprecated = true`.

**Visual state:**
- dashed border (`strokeStyle(dash: [6, 4])`, color `.red.opacity(0.6)`)
- header badge: "Action unavailable"
- form body dimmed (`.disabled(true)`, opacity 0.4)
- "Execute" button disabled, label changed to "Unavailable"
- VoiceOver: "Orphan card, action unavailable. {Card.displayName}. Context menu available."

**Context menu:**
1. **Reassign similar action…** (`⌘R`) — a picker with candidates ranked by similarity to the original action: first by `method` match, then by normalized Levenshtein distance over `path` segments, then by `summary`. After reassignment, form fields reset to the new action's defaults with a warning "Review default values — the schema may have changed."
2. **Mark as deprecated** — switches state to `deprecated`; execution is permanently blocked, the card stays visible for documentation purposes.
3. **Delete card** (destructive) — `NSAlert` `.critical` with confirmation.

**Audit:** every orphan-creation and orphan-resolution event is written to `audit_log` with `event_kind ∈ {orphan_created, orphan_rebound, orphan_marked_deprecated, orphan_deleted}`.

### 4.6 Execution

CORE is **a single native process**. There is no proxy server, no browser, and no HTTP back-end of CORE between the UI and the upstream API. All requests go straight from the macOS app through **`URLSession`**.

**Executor architecture:**

- `ExecutionEngine` — an `actor` (Swift Concurrency). Holds a `[SourceID: SourceClient]` dictionary.
- Each `SourceClient` is a separate `URLSession` with its own `URLSessionConfiguration`:
  - `timeoutIntervalForRequest = 30` (overridable at the Source level).
  - `timeoutIntervalForResource = 300`.
  - `httpAdditionalHeaders` — static Source-level headers.
  - `waitsForConnectivity = true` (for spotty WiFi).
  - `requestCachePolicy = .reloadIgnoringLocalCacheData`.

**Card execution pipeline:**

1. **Collect form values** from the SwiftUI form → a `[String: Any]` dictionary.
2. **Validate against the card's JSON schema** (`required`, `pattern`, `minimum`, `maximum`, `enum`). An error ⇒ field highlight in the form, the request does not fire.
3. **Build the `URLRequest`**: substitute path parameters, build the query string via `URLComponents`, serialize `request_body` per `content-type` (`application/json`, `multipart/form-data`, `application/x-www-form-urlencoded`).
4. **Attach credentials** through `CredentialAttacher` (reads Keychain, adds header / query / OAuth Bearer; for OAuth — triggers a proactive refresh §4.3).
5. **Per-source rate limiting** — a token-bucket actor: by default `rate = 10 req/s`, `burst = 30`. Exceeding ⇒ `await` until a token is available. Configurable at the Source level.
6. **Execution** through `URLSession.data(for:)` / `bytes(for:)` / `download(for:)` depending on the response type.
7. **Latency measurement** — `ContinuousClock` from request build to last byte of response.
8. **Audit log entry** (§4.6+) — a row with `started_at`, `duration_ms`, `status_code`, `bytes_sent`, `bytes_received`, `error?`. Payload **is not written by default**; enabled via a per-Source toggle (consistent with §10 risk #8).

**Streaming responses:**
- **SSE (`text/event-stream`)** and **chunked transfer-encoding** are processed via `URLSession.bytes(for:)` → `AsyncSequence` of lines. Each event/chunk is incrementally pushed into `ResultPanelViewModel.append(chunk:)`.
- **Binary responses** ⇒ `URLSession.download(for:)` to a temporary file, then **`NSSavePanel`** opens.

**Cancellation:**
- Each execution is a separate `Task` stored in `CardViewModel.executionTask`.
- The `Cancel` button in the card header (visible only while `executionTask != nil`) calls `executionTask?.cancel()`.

**Error classification and UX:**

| Category | Example | Card UX |
|---|---|---|
| Network unreachable | `NSURLErrorNotConnectedToInternet`, `-1009` | Banner "No network", `Retry` |
| Timeout | `NSURLErrorTimedOut`, `-1001` | Banner "Upstream did not respond within N s", `Retry` + link to Source timeout settings |
| TLS error | `NSURLErrorServerCertificateUntrusted`, `-1202` | Red banner "TLS failed", no `Retry` |
| HTTP 4xx (validation / auth) | 400, 401, 403, 422 | `Fix input` (highlight fields by `errors[*].path`) or `Fix auth` (opens §4.3 for the Source) |
| HTTP 4xx (rate limit) | 429 | Banner with `Retry-After`, button auto-disabled for the indicated time |
| HTTP 5xx | 500, 502, 503 | Banner "Upstream error", `Retry` with exponential backoff |
| Cancelled | `CancellationError` | Gray banner "Cancelled", no audit-log failure entry |

CORS, cookie jar, CSRF — **do not exist in this model**. CORE is not a browser.

#### 4.6+ Audit log retention & UI

**Storage:** a separate SQLite store per Project: `~/Library/Application Support/CORE/audit/<project-id>.sqlite`.

**Defaults:**

| Parameter | Default value |
|---|---|
| Max size | **100 MB** per Project |
| Max age | **90 days** |
| Rotation trigger | any of the above, **whichever comes first** |
| Strategy | FIFO: oldest entries are deleted |

All configurable in **Settings → Storage → Audit log**.

**Disk-full behavior:**
1. Logging is **paused** (in-memory flag).
2. The UI shows a persistent banner: **"Audit log paused — disk full"** with a **"Free up"** button.
3. The button leads to Settings → Storage → Audit log management.
4. Cards execute as usual — execute is not blocked by missing audit.
5. Once space is freed, logging resumes automatically.

**Browse UI** (`Window → Audit Log`, `⇧⌘L`) — a separate window, minimum size 900 × 600 pt, three-pane:

- **Left pane — filters** (220 pt): Picker "Source" / "Action" / "Status" (All/2xx/4xx/5xx/Error); DatePicker "From" / "To"; search by `path`/`error`/`requestId`; "Reset filters".
- **Center pane — list:** a table with sortable columns (time, source, method+path, status, latency). 4xx/5xx rows use a red secondaryLabel. `Return`/double-click → details.
- **Right pane — details:** labels (Started, Duration, HTTP status, Request ID); if `log_payloads=true` — "Request" / "Response" sections; on error — "Error trace".
- **Footer:** "Showing N of M entries" | "Used: X MB" | "Manage retention…"
- **Toolbar Export:** NDJSON / CSV — exports only the current filtered selection to `~/Downloads/`.

**Per-Source `log_payloads` toggle:** the field `Source.logPayloads: Bool = false`. If `true`, full request and response payloads are written to audit (with a PII warning tooltip). If `false`, metadata only. This resolves the conflict with §10 risk #8: there is no global setting.

**Debug nudge on card failure:** if a card returns `4xx`/`5xx`/network error **and `Source.logPayloads = false`** — an inline prompt appears in the result panel:

> "Could not determine the cause from metadata. Enable payload logging for **{Source.name}** for 1 hour?"
>
> Buttons: **"Enable for 1 h"** (primary) / **"Not now"** / **"Don't ask again for this Source"**.

On clicking "Enable for 1 h": `Source.logPayloads = true` temporarily, with an automatic `expiresAt = now + 1h` (a background timer flips it back to `false` on expiry). A badge next to the Source name shows "🔍 payload logging on (47m left)". The user can cancel it earlier in Source settings.

"Don't ask again" stores `Source.suppressDebugNudge = true` (per Source); reset on credential rotation or on Source.refresh-spec.

### 4.7 App authentication

CORE is a native macOS app with no server component. Concepts like "session cookie", "CSRF", "rate-limit by IP" do not apply and **are not used**. They are replaced by Apple's native mechanisms.

**First-run signup:**

- On first launch a `Welcome` screen is shown with fields: `displayName` (required) + `email` (optional, only for future iCloud binding).
- **No password is required in MVP.** The account is created locally and bound to the macOS user via Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, access group `<TEAM_ID>.com.core.shared`, `kSecAttrService = com.core.account`).
- The `User` record (SwiftData) holds `id: UUID`, `displayName`, `email?`, `createdAt`, `keychainAccountRef: UUID`. No `password_hash`, `bcrypt`, or `session_token`.

**Login gate (optional):**

- By default the login gate is **off** — the app opens directly into the workspace.
- In `Settings → Privacy & Security` the user can enable one of two modes (xor):
  - **Passcode (4–8 digits)** — stored in Keychain as `PBKDF2-HMAC-SHA256(pin, salt, 600_000 iterations, 32 B)`; salt is 32 bytes from `SecRandomCopyBytes`. Plain SHA-256 without a KDF is unacceptable — a 4-digit PIN can be brute-forced in seconds on M1, and the Keychain blob could in theory end up in a dump. Cost parameters are tunable in `Settings → Privacy & Security` (minimum 100k iterations).
  - **Touch ID / Face ID** — through `LocalAuthentication.framework` (`LAContext.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics)`) with fallback to the macOS user's passcode.
- If biometric capability is unavailable (a Mac without Touch ID), the Touch ID option is hidden in the UI.

**Throttling and lockout:**

- **Touch ID / Face ID** — uses the system `LocalAuthentication` throttle. CORE does not duplicate this logic.
- **Passcode** — CORE keeps a counter in Keychain (`failedPasscodeCount`, `lockoutUntil`):
  - 5 consecutive failed attempts ⇒ a 60-second lockout (the UI shows a countdown).
  - Any successful attempt resets the counter.
  - Lockout data lives in Keychain, so restarting the app does not bypass the lock.

**Multi-account on a single Mac:**

- **Not supported in MVP.** One macOS user = one CORE account.
- Multiple macOS users on the same physical Mac — each has their own home directory, their own SwiftData store, and their own Keychain namespace; CORE handles this transparently.

**Roadmap (not MVP):**

- Post-MVP — **iCloud account binding** through `CloudKit` (`CKContainer` + private database) for cross-device sync of `Project` / `Source` / `Dashboard` (without secrets).
- The architecture must preserve a migration path: `User.id` becomes stable across devices via the CloudKit `recordID`.

#### 4.7+ First launch — UX

**Welcome window** — a titleless modal with three side-by-side cards (`HStack`, spacing 20 pt):

| Card | Title | Subtitle | Action |
|---|---|---|---|
| 1 | Create your first project | Import Swagger, Postman, or text documentation | Primary "Get started" |
| 2 | Import a backup | Restore settings from a `.corebackup` file (v1.1) | Secondary "Choose file…" |
| 3 | Explore an example | Demo project with the public Petstore API | Tertiary "Open example" |

**Identity form** — two fields (`Name`, `Email optional`); no password required.

**Toggle "Protect the app with a password?"** — off by default. If turned on → a radio group:
1. **Touch ID / Face ID** (available only when `LAContext().canEvaluatePolicy(...)` returns `true`).
2. **Passcode** (6 digits, with confirmation).

**The "Get started" button** is enabled as soon as the "Name" field is filled (≥1 character). It saves the `User` record in SwiftData, closes Welcome, and opens the main Navigator.

### 4.8 Documentation export to Markdown

A `.zip` archive per Project contains:

- `README.md` — Project overview, list of sources, dashboards.
- `sources/<source>.md` — auth method (no secrets), all selected actions with parameter tables and response examples. Examples come from the schema (deterministic), not from audit history.
- `dashboards/<dashboard>.md` — list of cards with positions.
- `generated/` — generated tests and pipelines (§4.14), if any.

Deterministic output for git-friendly diffs. **Markdown export is documentation only, not a full configuration for round-trip import**; round-trip uses `.corebundle` (§4.10, v1.1).

### 4.9 AI/Agent provider selection

- The user can choose any AI provider (OpenAI, Anthropic Claude, local models via Ollama/LMStudio, etc.) for the LLM features in the app (documentation parsing, script/pipeline and test generation).
- Settings store the corresponding API keys (Keychain) or Base URL for the selected providers.
- **Multi-provider** is supported simultaneously: `AISettings.providers: [Provider]`, each with `apiKeyRef` (Keychain), `baseUrl`, `selectedModel`, `monthlyBudgetUsd`.
- **Per-feature override**: separate fields `parsingProviderId`, `testGenProviderId` — the user can use, for example, Anthropic for parsing and a local Ollama for tests.
- **Empty state**: if no provider is configured, the buttons "Generate tests", "Import text via LLM" — `isEnabled = false` with the tooltip "Configure an AI provider in Settings → AI".

#### 4.9+ AI provider settings — UX

**Settings → AI tab** — a sidebar with the list of providers (OpenAI / Anthropic / Ollama / Custom); status badge "Configured"/"Not configured".

**Provider form:**
- **API key**: `SecureField`, masked, `kSecClassGenericPassword`, `service = com.core.ai.{provider}`. The "Change key" button unlocks editing.
- **Base URL**: default for OpenAI/Anthropic; for Ollama — `http://localhost:11434`.
- **Model**: a picker with auto-load (with a refresh arrow button next to it).
- **Monthly budget (USD)**: `Stepper` + text field. 80% → yellow warning; 100% → hard stop, inline banner "Budget exhausted".
- **"Test connection" button**: a probe request that shows latency and the number of models inline.

**Feature overrides:** picker "Documentation parsing: {provider}" / "Test generation: {provider}".

**Empty-state banner** (if no provider is configured): "No provider configured. LLM features will be unavailable: text documentation import, test and pipeline generation." + a "Configure provider" button.

### 4.10 Import/Export and persistence

> **Revised after critique.** The full `.corebundle` cycle (encrypted archive `Project + Sources + Actions + Cards + Dashboards + AuditLog`) is **moved from MVP to v1.1**. Reason — MVP scope risk: the crypto stack (Argon2id + AES-256-GCM + atomic file ops) and the corresponding UX need two weeks of work with QA, which would crowd out focus from §4.6 and §4.12.

**MVP keeps (P0):**

- **SwiftData auto-save** through `ModelContext.save()` debounced 500 ms after each mutation. Transactions are wrapped in `try modelContext.transaction { … }` for atomicity of drag&drop and other multi-step operations.
- **Explicit "Save" (⌘S)**: forced `save()` + a snapshot point written to `~/Library/Application Support/CORE/snapshots/<project-id>/<timestamp>.sqlite` (rolling, last 10 snapshots, gzip).
- **"Save All" (⇧⌘S)** — for all open Projects.
- **Rolling daily snapshots** — automatic daily snapshot + on every import/refresh-spec. Kept for 7 days, then rotated. Plus 30-day daily snapshots for historical rollback.
- **Crash recovery** — at startup CORE checks the clean-shutdown marker (`UserDefaults.lastCleanShutdownAt`); if missing — a sheet "Recover unsaved changes?" with a timestamp and "Discard" / "Restore" buttons.
- **Toolbar status indicator**: `Saved` / `Saved N s ago` / `Unsaved changes` (orange) / `Saving…` (spinner) / `Save failed` (red + Retry).
- **"Project History"** (Time Machine style) in `File → Browse Project History…`: pick a snapshot to roll back to.

**v1.1 — full `.corebundle` (post-MVP):**

- A ZIP archive with a fixed layout: `manifest.json` + `snapshot/core.sqlite[.sha256]` + `secrets/secrets.enc[.kdf.json]` + `assets/` + `generated/` + `audit/audit-log.ndjson` + `README.md`.
- Required `manifest.json` keys: `bundle_format_version`, `core_app_version`, `schema_version`, `exported_at`, `project_id` (stable UUID), `project_name`, `secrets_mode`, `contents`, `checksums`, `compatibility.min_app_version`. On import, collisions match by **`project_id`**, not by filename.
- Three secret modes:
  - `none` (default) — placeholder refs; suitable for sharing.
  - `password-encrypted` — Argon2id (m=64 MiB, t=3, p=4), 16 B random salt, AES-256-GCM, fresh per-export key derivation; deterministic counter nonce per file inside the zip.
  - `keychain-bound` — Keychain references only (absent after transfer to another machine; the UI warns about this with an **explicit modal** listing missing creds).
- **Schema migration:** forward-incompatible (a v0.5 bundle on a v1.0 app — migrator chain with fixture tests; a v2.0 bundle on a v1.0 app — refuse-with-message, no silent corruption).
- **Atomic import:** always into a sandboxed temp, validate (`manifest.json` schema, SHA-256 cores), `FileManager.replaceItem` swap.
- **Import preview** before commit: the user sees a diff (N actions added / M removed / K changed) and can abort.
- **Undo of import**: a pre-import SwiftData snapshot in `~/Library/Application Support/CORE/.snapshots/` with 24h retention; `File → Undo Last Import` reverts to the previous state.
- **Partial export**: a single Source / Dashboard, not just the whole Project. Closes the team-sharing case.
- **Bundle size limits:** warning at >100 MB (option for streaming export); refuse at >2 GB.
- **iCloud Drive**: optional folder `~/Library/Mobile Documents/iCloud~app~core/Documents/`. CORE does **not** use `NSPersistentCloudKitContainer` — a bundle is an explicit export action, not a background sync. Export in `none` mode is forbidden to iCloud unless the bundle is stripped (the UI blocks the destination).
- **Share Sheet warning**: a mandatory sheet "CORE will automatically exclude API keys and tokens from the file being shared" with a `Don't show again` checkbox.
- **CLI/headless** (`core-cli`): `bundle export/import/run --bundle file.corebundle --action <id> --input form.json` for CI; respects `secrets_mode`; reads env `CORE_SOURCE_<id>_TOKEN` for `none` bundles.
- **NFR**: bundle < 500 KB without assets, < 5 MB with typical assets; export < 1 s (200 actions); import < 2 s without migration, < 5 s with migration; Argon2id ≈ 500 ms on M1.

**Conflict with §4.8 (Markdown export):** both are kept. §4.8 = a human-readable doc for Confluence/git diff (deterministic, no secrets, not round-trip-able); §4.10 = round-trip portable state (with optional secret encryption).

**MVP cross-machine migration (without `.corebundle`):**

The snapshots from §4.10 P0 are **bound to this device's Keychain** and **are not portable**. During the MVP window (until v1.1), migration between Macs is done manually:

1. On the old machine: `File → Export Documentation` (§4.8) — produce a Markdown archive listing Sources, auth schemes (no secrets), Actions, Dashboards, Cards.
2. On the new machine: reinstall CORE, create a new account (§4.7).
3. For each Source from the documentation — repeat the import using the same OpenAPI / Postman / text doc URL.
4. For each auth — re-enter credentials from scratch (they never left the previous Keychain).
5. For LLM-extracted Sources — re-extraction costs tokens; the alternative is `.corebundle` in v1.1.

This is a documented MVP limitation, not a bug. Users for whom migration is critical should wait for v1.1 or stay on a single Mac.

### 4.11 Entity lifecycle

Unified CRUD operations + cascade semantics for all managed entities.

#### 4.11.1 Project

| Operation | Behavior |
|---|---|
| **Create** | A form with `name`. Spawns an empty Project with a default Dashboard. |
| **Rename** | In-place inline edit in the sidebar; uniqueness of the name is not required. |
| **Duplicate** | Deep copy: all Sources (without Keychain credentials), Actions, Cards, Dashboards. The audit log is not copied. |
| **Archive (soft)** | The Project disappears from the active list and is available in the sidebar's "Archive" section. No cascade effects; cards are not executed. |
| **Delete (hard)** | Double confirmation (typing + 5-second cooldown). Deletes the Project + cascade. |

#### 4.11.2 Source

| Operation | Behavior |
|---|---|
| **Create** | Through 3 paths from §4.1 (OpenAPI/Postman) or §4.2 (LLM extraction). |
| **Refresh-spec** | Kicks off the re-ingest pipeline from §4.12. |
| **Disconnect** | Keeps Actions and Cards but **breaks credentials**: best-effort upstream revocation (§4.3 OAuth revocation), then `SecItemDelete` for all Keychain entries with this source-id. The cards' UI shows a warning "Re-authenticate to use". |
| **Delete (hard)** | Cascade: deletes Actions, orphaned Cards transition to `orphan` (§4.5+) or are deleted along with them — at the user's choice in the dialog. Best-effort upstream revocation for OAuth tokens + Keychain cleanup. |

#### 4.11.3 Action

- **Auto-create** — during §4.1/§4.2 import.
- **Manual add** — a form with fields `method`, `path`, `summary`, `params[]`, `request_body schema`, `auth-override`. `origin = 'manual'`.
- **Soft delete on re-ingest** — if §4.12 detects that an Action has disappeared from the upstream spec, `isDeprecated = true`, `deprecatedAt = Date()` are written. Kept for 30 days.
- **Hard delete** — after 30 days, **if** no Card uses it. Otherwise it stays in `deprecated` state until the user makes an explicit decision.

#### 4.11.4 Card

| Operation | Behavior |
|---|---|
| **Create from Action** | From the §4.4 selection screen or from the Action context menu. |
| **Duplicate** | Copies `displayName`, `defaultValues`, `position`, with a new `id`. |
| **Detach** | Move to another Dashboard within the same Project. |
| **Orphan handling** | See §4.5+. |
| **Delete** | Hard delete. |

#### 4.11.5 Cascade matrix

| Delete → | Sources | Actions | Cards | Dashboards | AuditLog | Credentials |
|---|---|---|---|---|---|---|
| **Project** | hard | hard | hard | hard | hard | Keychain cleanup |
| **Source** | — | hard | orphan or hard (choice) | — | retained | Keychain cleanup |
| **Action** | — | — | orphan | — | retained | — |
| **Card** | — | — | — | — | retained | — |
| **Dashboard** | — | — | hard (only this dashboard's cards) | — | retained | — |

#### 4.11.6 Soft-delete window

All hard-delete operations on Project / Source level go through the **Trash** (Settings → Storage → Trash). **30 days** to recover; afterwards, the actual hard delete with cascade happens.

#### 4.11.7 Keychain cleanup

On hard-delete of a Source CORE calls:

```swift
let query: [String: Any] = [
    kSecClass as String: kSecClassGenericPassword,
    kSecAttrService as String: "com.core.credential",
    kSecAttrAccount as String: "credential:\(credentialUUID)"
]
let status = SecItemDelete(query as CFDictionary)
```

for each credential type. On Project cascade-delete — batched for all its Sources. `errSecItemNotFound` is not an error — the credential simply did not exist.

#### 4.11+ Delete confirmation — UX

**Project deletion** — `NSAlert` `.critical`:

> Delete project "{Project.name}"?
>
> This will permanently remove **X sources**, **Y actions**, and **Z cards**. Keychain credentials will be wiped.

Inline accessory: a text field "Type the project name to confirm: [{Project.name}]". The "Delete" button (destructive) is enabled only when:
1. The typed text matches the project name, **and**
2. 5 seconds have passed since the alert appeared (countdown in the button label: "Delete (4…)" → "Delete (0…)" → "Delete").

Checkbox: "I understand this is irreversible" — must be checked.

By default it's a soft delete to Trash. "Delete permanently" (skip Trash) — only in advanced mode (Option-click on "Delete").

**Source deletion** — a lighter `NSAlert` `.warning` with a 3-second cooldown and an "I understand" checkbox. No typing confirmation. Soft delete to Trash by default.

### 4.12 Re-ingest (refresh spec)

> **MVP P0.** Closes a previously-tracked BLOCKING gap.

#### 4.12.1 Triggers

- **Manual** — a "Refresh spec" button in the Source Inspector (`⌘⌥R` with focus on the Source).
- **Auto** (opt-in, per Source) — every **24 hours** while the app is open. Configured in Source settings; off by default.

#### 4.12.2 Pipeline

```
1. Download fresh spec   →  same path as the original import (§4.1/§4.2)
2. Parse                 →  normalized Action[] (candidate set)
3. Diff vs current       →  match against this Source's existing Actions
4. Bucket result         →  Added / Removed / Changed / Unchanged
5. Present to user       →  diff screen with per-bucket controls (§4.12+)
6. Apply (transactional) →  one `ModelContext.transaction { ... }`, rollback on cancel
```

#### 4.12.3 Matching strategy

1. **Primary:** `operationId` (if both sides have it).
2. **Fallback:** `(method, path)` — exact match.
3. **Rename suggestion:** ≥80% Levenshtein similarity → CORE proposes "is this a rename?". The user confirms or rejects.

#### 4.12.4 Buckets

| Bucket | What's shown | Bulk actions |
|---|---|---|
| **Added** | New Actions | Accept all / Skip all / Review individually |
| **Removed** | Actions that disappeared | Mark deprecated all / Delete all / Review individually |
| **Changed** | Schema / params / summary changed | Accept changes / Keep current / Review individually |
| **Unchanged** | Identity and schemas match | (informational) |

#### 4.12.5 Transactionality

All changes are applied **in a single transaction**. Cancel on the diff screen — nothing is written. An exception during apply — full rollback, error toast with the reason.

#### 4.12.6 Impact on Cards

Cards on `Removed` Actions transition to `orphan` (§4.5+). Re-ingest **does not delete** cards automatically.

#### 4.12.7 LLM-extracted sources

- Re-ingest for a text-doc Source is an **opt-in button**, not auto.
- Before kickoff — a pre-flight with a token estimate and dollar cost (through the active AI provider from §4.9).
- Caching by per-page `contentHash` (§4.13) lets unchanged content be skipped.

#### 4.12+ Re-ingest diff — UX

A **diff sheet** appears as `NSPanel.beginSheet` over the main window. Title: "Spec changes — {Source.name}". Four tabs:

| Tab | Contents |
|---|---|
| Added (N) | New actions |
| Removed (N) | Actions no longer present |
| Changed (N) | Changes to schemas/params/summary |
| Unchanged (N) | Unchanged (informational) |

**Action row:** `[METHOD]` badge → path → summary → change badges. Rows in "Removed" with bound cards show an inline hint "Has card: {Dashboard} → {Card}" + a "Pick replacement…" button (opens the picker from §4.5+).

**Toolbar above the list:**
- "Accept all" — applies all changes in the current tab.
- "Skip all" — rejects them all.
- "Review each" — sequential review (`↓`/`↑`/`Space`).

**Footer:** "Apply" (primary, `Return`) and "Cancel" (`Escape`). **Nothing changes until Apply** — the diff is atomic.

### 4.13 URL crawling for text Sources

#### 4.13.1 Three modes

| Mode | Description | Default |
|---|---|---|
| **Single page** | Only the given URL, no following links. | ✓ |
| **Sitemap-driven** | CORE looks for `/sitemap.xml`, filters by same-origin, caps the total count. | |
| **Breadth-first crawl** | The user picks `depth ∈ {1, 2, 3}`. CORE walks links breadth-first to that depth, only within the same origin. | |

#### 4.13.2 Pre-flight preview

- **List of URLs** that will be downloaded (max 100 in the preview, with a "Show all" link).
- **Estimated tokens** — an approximate sum of the tokenized content after SwiftSoup HTML cleanup.
- **Estimated cost** — in dollars, via the active AI provider's pricing.
- **Per-URL checkboxes** — all selected by default; the user can uncheck URLs they don't want LLM-processed (e.g., `/changelog`, `/pricing`, `/blog`). The total tokens/$ estimate updates in real time.
- **User confirmation required** — the "Proceed" button is disabled until the "I understand the cost" checkbox is checked.

#### 4.13.2+ Section-level opt-out (post-fetch, pre-LLM)

After pages are downloaded but **before LLM extraction**, CORE shows an intermediate **Section Picker** screen:

- For each page — its structure as a tree view by `<h1>/<h2>/<h3>` headings (after SwiftSoup cleanup).
- Per-section checkboxes (all selected by default); each section shows tokens/$ estimate.
- Bulk action buttons: "Select all", "Deselect all", "Smart select" (heuristic: sections with words `endpoint`, `request`, `response`, `parameters`, `auth`, HTTP methods; the rest are deselected).
- The user can uncheck irrelevant sections (changelog, FAQ, pricing, marketing blocks) → tokens are saved.
- Footer: an updated summary "Selected: N of M sections, ~X tokens, ~$Y cost" + an "Extract" button (primary) / "Back" / "Cancel".

The Section Picker is opt-out (skip → extract everything). If the user **cancels** after pre-flight but before the Section Picker, the cached pages stay in `~/Library/Caches/CORE/crawl/<source-id>/` for 24 hours so a repeat import doesn't pay for re-downloading.

#### 4.13.3 Robots.txt and rate limiting

- CORE downloads the host's `robots.txt` and **excludes** disallowed paths.
- **User-Agent**: `CORE/<version> (+https://core.app/bot)` — explicit, customizable in Settings → Network. Some portals block the default URLSession UA.
- **Rate limit:** 1 request/second per host.
- 429 → exponential backoff (2s, 4s, 8s, give up after 3 attempts for that page).

#### 4.13.4 Per-page cache

Each downloaded page is stored under the key `SHA-256(content)`. On re-ingest, LLM extraction is skipped for pages whose hash hasn't changed.

### 4.14 Test/Pipeline generation

> Delivers on the promise of §2.1 ("API test generation through `*.curl`", "script and CRUD-pipeline generation").

#### 4.14.1 Inputs

- A set of **selected Actions** (≥1) from a single Project. They may come from different Sources.
- Optionally — a **"happy path" sequence**: the user orders the Actions and specifies how each step's output feeds the next step's input (via a jq expression).

#### 4.14.2 Outputs

| File | Type | Purpose |
|---|---|---|
| `tests/<id>.curl` | Bash with a single `curl` invocation | Smoke test for a single Action. Form-driven defaults are filled in. Run: `bash tests/<id>.curl` or `core-cli run`. |
| `pipelines/<id>.sh` | A multi-step bash with `jq` | A CRUD chain (login → create → read → delete). Inputs from env, outputs piped through `jq -r '.id'`. |
| `pipelines/<id>.json` | Declarative JSON | The same chain for `core-cli run --pipeline pipelines/<id>.json`. Cross-platform. |
| `fixtures/<id>.csv` | CSV with parameter rows | Data-driven execution: one Action × N CSV rows → N requests. The first row is a header with card parameter names; each subsequent row is a separate run. |
| `fixtures/<id>.runner.sh` | Bash wrapper around the CSV | Reads `fixtures/<id>.csv`, for each row runs the matching `tests/<id>.curl` with placeholder substitution; aggregates output into `runs/<id>-<timestamp>.ndjson`. |

#### 4.14.2+ Data-driven (CSV) execution

For regression and load smoke tests, CORE can execute **a single Action many times** with different parameter values:

1. In the card UI — a **"Generate CSV fixture…"** button → opens an `NSSavePanel` with the template `fixtures/<action-name>.csv`. The header lists every card parameter; the first row is the current `defaultValues`.
2. The user edits the CSV in Numbers/Excel/any editor: adds rows of test data, removes/adds columns at will (CORE only honors those that match parameter names).
3. In the card UI — a **"Run from CSV…"** button → an `NSOpenPanel` filtered to `.csv`. CORE parses, validates against the Action's JSON schema (rows with errors are flagged), shows a preview table "N valid, M invalid" + a "Run all valid" button.
4. Sequential execution that respects `Source.rateLimit` (§4.6); progress: a `ProgressView` with countdown and Cancel.
5. Results are aggregated in the card's "Runs" tab: status code, latency, response payload (truncated to 1 KB), per-row diff against the first successful response (for regressions). Export to NDJSON / CSV.
6. The CSV fixture is included in the `.corebundle` (§4.10 v1.1) and in the Markdown export (§4.8) as an examples table.

Closes the §10 risk: the absence of data-driven scenarios in MVP made QA users (Yuri from vibe-test VT-3) dependent on external scripting.

Example `pipelines/<id>.sh`:

```bash
#!/usr/bin/env bash
set -euo pipefail

: "${CORE_BASE_URL:?missing}"
: "${CORE_TOKEN:?missing}"

USER_ID=$(curl -fsS -X POST "$CORE_BASE_URL/v1/users" \
  -H "Authorization: Bearer $CORE_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"email":"test@example.com"}' | jq -r '.id')

curl -fsS "$CORE_BASE_URL/v1/users/$USER_ID" \
  -H "Authorization: Bearer $CORE_TOKEN"
```

#### 4.14.3 Generation strategy

- **Pure curl** — **deterministic templating** from the Action's JSON schema. No AI.
- **Pipelines** and **prose docs** — AI provider from §4.9. If AI is not configured, the "Generate pipeline" button is disabled.

#### 4.14.4 Storage and export

- Artifacts are part of Project state and end up in the `.corebundle` on v1.1 export.
- In MVP — a "Generated" tab in the UI with a list, "Reveal in Finder", "Copy as command".

#### 4.14.5 Regen detection

If the underlying Action has changed (through manual edit or re-ingest §4.12 `Changed` bucket), `isStale = true`. The UI shows a "Stale" badge and a **"Regenerate"** button (per artifact or bulk). Regen is **on demand**, not automatic.

### 4.15 AI Agent Layer (preview in v1.2, full in v2.0)

> **Status:** Architectural preview. Not in MVP. Documented here so current architectural decisions (cards as type-safe schemas, audit, budgets) stay compatible with the future agent layer. Not implemented until v1.2.

#### 4.15.1 Concept

Each Card in CORE is a **type-safe tool in the function-calling LLM API sense** (OpenAI tools, Anthropic tool use, Ollama function-calling). A card already has:
- a name (`displayName` or `operationId`)
- a description (`summary` from OpenAPI)
- a JSON schema for parameters (`requestSchema`)
- an execution runtime (§4.6 ExecutionEngine)

This means **a CORE dashboard is automatically an MCP-server-style toolset**. A separate section is needed only for a chat UI on top of these tools and the corresponding security/budget policies.

#### 4.15.2 Chat UI

- A separate "Agent Chat" window (`⌘⇧A`) or a side panel in dashboard mode.
- The user types: "find this customer's last 10 orders for client `X` and show them as a table".
- The LLM (the active AI provider from §4.9) receives: (a) a system prompt describing the available cards on the current dashboard as tools, (b) the user's request, (c) brief context from previous tool calls in the session.
- The LLM picks a card, fills in parameters, returns a `tool_call`. CORE executes through the same §4.6 pipeline and feeds the result back to the LLM.
- The LLM summarizes: "Last 10 orders: ..." — the UI shows the text + a collapsible table + a "Show the card that was invoked" link.

#### 4.15.3 Safety and controls

- **Approval mode** (default for destructive operations): for a tool call with `method ∈ {POST, PUT, PATCH, DELETE}` CORE shows a modal "The agent wants to execute: `POST /charges` with `{amount: 5000, currency: usd}`. Allow?" — Allow / Always allow for this card / Deny.
- **Auto-execute mode** (for read-only `GET`): allowed by default, with the option to limit via Settings → Agent → Allowed tool methods.
- **Per-message audit:** every chat session = an entry in the audit log (§4.6+) with all tool calls, tokens used, dollar cost, and duration.
- **Token budget:** a separate monthly cap for agent chat — `Settings → Agent → Monthly budget`. Exceeding it is a hard stop.
- **Secret scrub** (§4.2 G-P10): all messages in history pass through the redact pipeline before the next prompt is sent; CORE NEVER passes real API keys or tokens to the LLM, even if they show up in the response payload.
- **A specific agent ≠ a CORE account.** The user can have several agent configurations ("QA agent", "Customer-success agent") with their own sets of allowed cards, prompts, and budget caps.

#### 4.15.4 Adaptive UI (v2.0)

- The user: "set up a panel for onboarding a new customer".
- The agent reviews available cards, picks the relevant ones (`POST /customers`, `POST /accounts`, `POST /invites`), arranges them in a new dashboard column in a sensible order, pre-fills shared fields (e.g., `tenant_id`).
- The user confirms / edits. The changes are part of the dashboard's undo stack (§4.5).
- This is **not a replacement** for manual curation — the user still sees every card and can edit it; the agent only speeds up setup.

#### 4.15.5 Architectural implications for MVP

So that v1.2/v2.0 can ship without an architectural refactor, **the MVP must already preserve**:

- Cards have a stable `operationId` or a deterministic ID (for the LLM tool name).
- `requestSchema` is stored in a format that trivially serializes to JSON Schema (for the LLM tools API).
- `ExecutionEngine` (§4.6) is an `actor` with no UI dependencies, allowing it to be invoked from a chat context.
- The audit log (§4.6+) has a `caller: 'user' | 'agent:<agent-id>'` field (added in MVP, populated as `'user'`).
- Token-budget tracking (§4.9) is extensible to additional `feature`s (`parsing`, `test_gen`, `agent_chat`).

None of these decisions adds work to the MVP — they only refine the existing architecture so that v1.2 does not require a rewrite.

#### 4.15.6 Competitive context

- **Custom GPT Actions** validated that the "1 endpoint = 1 tool in chat" pattern works in production with millions of users.
- The limitations of GPT Actions (30 ops/GPT, 1 MB schema, no localhost, OpenAI vendor lock-in) are exactly what CORE removes through its native architecture.
- None of the direct competitors (Apidog, Mintlify, Stoplight, Retool, Tooljet) yet has this layer in production. This is **CORE's main moat for 2027+**.

---

## 5. Non-functional requirements

| Aspect | Target |
|---|---|
| Spec parsing latency (200 endpoints, OpenAPI) | < 3 s |
| Text extraction latency (10K-word document) | < 30 s end-to-end |
| Card form render | < 200 ms |
| Concurrent active cards (one instance) | 50+ |
| Platforms | **macOS 14+ (Apple Silicon & Intel) first**; Windows/Linux — out of MVP scope |
| Secrets at rest | Apple Keychain (`kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`, access group `<TEAM_ID>.com.core.shared`) |
| Audit log storage | Local SQLite per Project. **Defaults and rotation are the single source of truth in §4.6+** (as of v0.3: 100 MB / 90 days, FIFO). |
| Distribution (MVP) | Downloadable `.dmg`, **Developer ID Application** signature + **Apple notarization** (`notarytool`). **Mac App Store deferred to v1.2** — requires a separate sandbox review (entitlements for Keychain access groups, custom URL schemes, security-scoped bookmarks). |
| Auto-update | **Sparkle 2.x** with EdDSA signing for Developer ID builds; self-hosted appcast `https://core.app/appcast.xml`. Opt-out in Settings → Updates. In MAS builds, replaced with native MAS auto-update. |
| RAM (resident set, idle) | ≤ 400 MB |
| RAM (peak, parsing OpenAPI with 200 actions) | ≤ 1 GB |
| CPU (idle, foreground) | ≤ 5% of one core |
| CPU (peak, parsing / LLM extraction) | ≤ 60% of one core, without blocking the main thread |
| Snapshot file size (Project up to 200 actions) | < 1 MB gzip |
| Auto-save debounce time | 500 ms |
| Snapshot retention (rolling) | 10 latest + 30-day daily |
| Dashboard render with 100 cards | 60 FPS scroll via lazy-mount (§4.5); cold-open <1.5 s to interactive |
| Soft cap of cards per dashboard | 300 with a warning banner on overflow |
| Form input debounce | 200 ms (validation + re-render); instant for the required marker |

---

## 6. Architecture

The architecture is implemented as a **Native macOS App**. The application is built on the Apple ecosystem (Swift, SwiftUI), where the UI and business logic run within a single native process. **No server component, no browser, no proxy.**

```text
┌─────────────────────────────────────────────────────────┐
│                 Native macOS App                        │
│                                                         │
│  ┌───────────────────────────────────────────────────┐  │
│  │                     SwiftUI                       │  │
│  │              (Views, ViewModels, State)           │  │
│  └─────────────────────────┬─────────────────────────┘  │
│                            │                            │
│                            ▼                            │
│  ┌───────────────────────────────────────────────────┐  │
│  │                 Swift Core Logic (actors)         │  │
│  │                                                   │  │
│  │  • OpenAPI/Postman Parser (Swift OpenAPI Gen)     │  │
│  │  • LLM Extractor (provider-agnostic)              │──┼──┼─▶ LLM API
│  │  • ExecutionEngine (URLSession, per-Source actor) │──┼──┼─▶ Upstream APIs
│  │  • OAuthCoordinator (ASWebAuthenticationSession)  │  │  │
│  │  • CredentialAttacher (Keychain)                  │  │  │
│  │  • AuditLogger (SQLite per-Project)               │  │  │
│  │  • SnapshotManager (rolling daily)                │  │  │
│  │  • ReIngestPipeline                               │  │  │
│  │  • TestGenerator (deterministic + LLM)            │  │  │
│  └─────────────────────────┬─────────────────────────┘  │
│                            │                            │
└────────────────────────────│────────────────────────────┘
                             ▼
                 ┌───────────────────────┐  ┌──────────────────┐
                 │  Local DB / State     │  │  Upstream API    │
                 │ SwiftData (main)      │  │  (anything the   │
                 │ SQLite (audit)        │  │   user adds)     │
                 │ Keychain (secrets)    │  │                  │
                 └───────────────────────┘  └──────────────────┘
```

### 6.1 Why the native stack (SwiftUI)

Using Swift/SwiftUI gives the best performance, minimal RAM consumption (no WebView/Electron overhead), and seamless integration with the macOS ecosystem (Keychain, native widgets, window manager, `LocalAuthentication`, `ASWebAuthenticationSession`, `NSSavePanel`/`NSOpenPanel`). Requests to upstream APIs go directly through `URLSession` without CORS issues.

---

## 7. Technology stack (recommended)

| Layer | Choice | Notes |
|---|---|---|
| Frontend (UI) | **SwiftUI** (macOS 14+) | Declarative UI, native components, excellent performance and animations. |
| Logic (Core) | **Swift 5.9+ / Swift 6** | Modern concurrency (`async/await`, actors), type safety. |
| OpenAPI parsing | **Swift OpenAPI Generator** | Native handling of specs, `$ref` support. |
| LLM / AI Agents | OpenAI, Anthropic, Ollama, LMStudio (provider-agnostic, multi-active) | Swift abstraction. Used for §4.2 and §4.14. |
| HTML cleanup | **SwiftSoup** | Strip nav/footer before LLM. |
| Database | **SwiftData** (main store) + **SQLite per-Project** (audit log) | The split reduces contention and lets audit be rotated independently. |
| Secrets | **Apple Keychain Services** | `kSecClassGenericPassword`, `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly`. |
| OAuth | **`ASWebAuthenticationSession`** (`AuthenticationServices.framework`) | With PKCE S256, custom URL scheme `core://oauth/callback/<source-id>`. |
| Local authorization | **`LocalAuthentication.framework`** | Touch ID / Face ID optional. |
| Distribution | **.dmg** with Developer ID + notarization for MVP; **Sparkle 2.x** for auto-update; Mac App Store — a separate effort in v1.2 |
| Observability | **OSLog** (Apple Unified Logging), Crashlytics (opt.) | macOS native logs. |

---

## 8. Data model (SwiftData / Local Store)

```swift
@Model
class User {
    var id: UUID
    var displayName: String
    var email: String?
    var createdAt: Date
    var keychainAccountRef: UUID  // reference to the Keychain entry
    // No password_hash, session_token in MVP
}

@Model
class AISettings {
    var id: UUID
    var providers: [AIProvider]   // [Provider]
    var parsingProviderId: UUID?  // per-feature override
    var testGenProviderId: UUID?
}

@Model
class AIProvider {
    var id: UUID
    var kind: String              // 'openai' | 'anthropic' | 'ollama' | 'custom'
    var keychainKeyRef: UUID?     // ref to API key in Keychain
    var baseUrl: String?
    var selectedModel: String?
    var monthlyBudgetUsd: Double?
}

@Model
class Project {
    var id: UUID
    var name: String
    var createdAt: Date
    var archivedAt: Date?         // soft archive
    var deletedAt: Date?          // soft delete (Trash)
}

@Model
class Source {
    var id: UUID
    var kind: String              // 'openapi' | 'postman' | 'text_doc'
    var baseUrl: String
    var rawInput: String
    var parsedPayload: Data       // JSONEncoded
    var authScheme: Data          // JSONEncoded
    var lastRefreshedAt: Date?
    var createdAt: Date
    var deletedAt: Date?
    var logPayloads: Bool         // per-Source audit toggle (§4.6+)
    var autoRefreshEnabled: Bool  // §4.12 auto re-ingest
    var rateLimit: RateLimit?     // override defaults
}

@Model
class Credential {
    var id: UUID
    var sourceId: UUID
    var kind: String              // 'api_key_header' | 'api_key_query' | 'basic' | 'bearer' | 'oauth2' | 'custom_headers'
    var keychainItemRef: UUID     // reference only; secret lives in Keychain
    var createdAt: Date
    var lastUsedAt: Date?
    var lastRotatedAt: Date?
    var lastFailedAt: Date?
    var lastFailureReason: String?
}

@Model
class Action {
    var id: UUID
    var sourceId: UUID
    var operationId: String?
    var method: String
    var path: String
    var summary: String?
    var requestSchema: Data       // JSONEncoded
    var responseSchema: Data      // JSONEncoded
    var origin: String            // 'openapi' | 'postman' | 'llm_extracted' | 'manual'
    var isSelected: Bool
    var isDeprecated: Bool
    var deprecatedAt: Date?
    var createdAt: Date
}

@Model
class Dashboard {
    var id: UUID
    var projectId: UUID
    var name: String
    var layout: Data              // JSONEncoded layout state
    var createdAt: Date
}

@Model
class Card {
    var id: UUID
    var dashboardId: UUID
    var actionId: UUID
    var position: Data            // JSONEncoded {x, y, w, h}
    var displayName: String?
    var defaultValues: Data       // JSONEncoded
    var isOrphan: Bool            // §4.5+
    var orphanState: String?      // 'active' | 'deprecated'
    var createdAt: Date
}

// AuditLog lives in a separate SQLite store, not SwiftData (§4.6+)
struct AuditLogEntry {
    let id: UUID
    let projectId: UUID
    let sourceId: UUID?
    let actionId: UUID?
    let cardId: UUID?
    let eventKind: String         // 'card_executed' | 'orphan_created' | 'reauth' | ...
    let startedAt: Date
    let durationMs: Int
    let statusCode: Int?
    let bytesSent: Int
    let bytesReceived: Int
    let requestId: String?
    let error: String?
    let payloadRequest: Data?     // only when Source.logPayloads = true
    let payloadResponse: Data?    // only when Source.logPayloads = true
}

@Model
class GeneratedArtifact {
    var id: UUID
    var projectId: UUID
    var kind: String              // 'curl_test' | 'pipeline_sh' | 'pipeline_json'
    var actionIds: [UUID]
    var content: String
    var isStale: Bool
    var createdAt: Date
    var regeneratedAt: Date?
}
```

**Credentials (API keys, OAuth tokens) are stored EXCLUSIVELY in Keychain**; SwiftData holds only `keychainItemRef`.

### 8.1 Schema versioning and migrations

All `@Model` entities are defined as conformant to `VersionedSchema`. Each model change is a new `Schema` version + a `MigrationPlan` chain (`SchemaV1 → SchemaV2 → SchemaV3`). Before automatic migration:

1. CORE takes an **auto-snapshot** of the SwiftData store into `~/Library/Application Support/CORE/snapshots/pre-migration-<fromVersion>-to-<toVersion>.sqlite` (gzip).
2. The migration runs in a sandbox copy, not in the live store. A failure → rollback, the original store is untouched.
3. On success → atomic `FileManager.replaceItem` swap; the old store is kept for 7 days in the snapshot folder.
4. On failure → a user-facing alert "Schema update failed. Your data is preserved in its previous state. Please contact support." with an "Export diagnostic bundle" button (no secrets).

Each new schema version goes through **fixture migration tests** in CI: a set of snapshots with realistic structures (10 actions, 50 actions, 50k actions) is run through the migration chain with integrity assertions.

Without this, migrating 50k+ Actions could corrupt the store (research: SwiftData production reports).

---

## 9. Roadmap

### MVP (~10–12 weeks for a team of 2–3 engineers — after a scope review and critic feedback)

> **Note on timeline:** the initial 6–8 week estimate (v0.2) has been extended to 10–12 after adding §4.12 re-ingest, §4.6+ audit UI, §4.5+ orphan handling, §4.14 test gen, §4.13 URL crawling. Critical paths — §4.5 schema-driven forms (oneOf/anyOf/binary/streaming), OAuth+PKCE+ASWebAuthSession, §4.12 transactional diff. If the team is smaller or the timeline is tighter — push to v1.0: §4.14 LLM pipelines (keep only deterministic `*.curl`), §4.13 sitemap/breadth-first crawl (keep single page), §4.12 auto re-ingest (keep manual only), §4.6+ NDJSON/CSV export.

- Welcome / first-run signup + optional Touch ID/passcode (§4.7).
- OpenAPI / Postman import (§4.1).
- Unstructured text import via LLM (§4.2, §4.13) — with a review screen.
- Auth setup: API key (header/query), basic, bearer, OAuth 2.0 with PKCE (§4.3).
- Multi-provider AI with per-feature override + budget cap (§4.9).
- Action selection screen (§4.4).
- Dashboard with cards (§4.5), oneOf/anyOf UX, streaming/binary responses, cancel.
- Native execution through URLSession (§4.6) with audit log (§4.6+).
- Lifecycle: rename / duplicate / archive / delete with cascade + Trash (§4.11).
- Re-ingest with diff view (§4.12) — *moved from v1.1 into MVP after vibe-test*.
- Orphan card handling (§4.5+).
- Auto-save + ⌘S + snapshots + crash recovery (§4.10 P0).
- Test/pipeline generation (§4.14) — `*.curl` (deterministic) + `*.sh`/`*.json` (LLM-driven).
- Markdown export (§4.8) — for documentation.
- Audit UI with filters and export (§4.6+).

### v1.0
- OAuth 2.0 additional flows (client_credentials, device_authorization).
- Custom auth headers.
- Multiple dashboards per Project (already in MVP, but with UI improvements).
- Detailed `Test connection` UI + diagnostics.

### v1.1
- **Full `.corebundle` import/export with Argon2id encryption** (§4.10) — *moved from MVP*.
- Partial export (a single Source / Dashboard).
- Import preview with diff and undo last import.
- iCloud Drive sync of bundles.
- Background refresh-spec with notifications.
- **Template Gallery** — pre-built `.corebundle` templates for popular APIs (Stripe Quick Start, Jira Admin, Slack Ops, GitHub Releases). Wix-style: "pick a template → enter the API key → ready dashboard in 30 seconds". Templates are community-contributed via github.com/core-app/templates.

### v1.2
- Custom-headers escape hatch.
- Action search across dashboards.
- Per-page caching for re-ingest LLM sources.
- **Mac App Store distribution** with a full sandbox review.
- **Plugin API** — Swift dynamically loaded plugins for pre-request transforms, response renderers, custom auth providers. Sandbox: a separate XPC process with limited entitlements (research: Appsmith #2033 — users have been asking for plugins for years).
- **§4.15 AI Agent Layer (preview)** — chat interface over cards; cards are exposed as function-calling tools to the active AI provider. The user types in chat "find this customer's last 10 orders for client X" → the agent picks the right cards itself, fills parameters, executes, summarizes. Tool binding via the cards' JSON schema (already in place). Per-message audit + token budget. See §4.15 below.

### v2.0
- Project sharing / multi-user mode (roles: owner, editor, viewer).
- iCloud account binding + cross-device sync (no secrets).
- OAuth login (Google, GitHub) for the CORE account.
- **Action chaining with an explicit DAG** — `Card.dependsOn: [CardId]`, `Card.outputBinding: jq-expression`, save-time cycle detection, items-vs-single contract. **Do not start implementation without an RFC** (research: Retool onSuccess hidden coupling, n8n data shape — the #1 user pain for years).
- **Adaptive UI / full §4.15** — the AI Agent rearranges the dashboard around a specific user workflow. The user says "set up a panel for customer onboarding" → the agent lays out relevant cards in sequence + pre-fills standard parameters.
- Scheduled actions.
- Cross-platform: Windows / Linux build (Tauri or Swift cross-platform).

---

## 10. Risks and open questions

1. **LLM extraction reliability is a make-or-break risk.** Vendor documentation varies wildly in format. Plan from day one: (a) a mandatory user review step (§4.2 step 8), (b) a feedback loop via storing `(chunk, llm_output, user_edits)` (§4.2 step 9), (c) per-source spend monitoring (§4.9 budget cap, §4.13 cost preview).
2. **Detecting authentication is harder than extracting parameters.** Many docs describe auth in prose. The LLM usually gets it right, but it must always show its guess for user confirmation (§4.3) instead of applying it automatically.
3. **Schema accuracy.** Real-world APIs have polymorphic responses, `oneOf`/`anyOf`, recursive types. §4.5 describes a fallback to a generic JSON editor for overly complex schemas.
4. **Token spend.** §4.13 pre-flight preview and §4.9 budget cap mitigate this. Consider: caching by document hash (§4.13.4), letting users pick sections for extraction, self-hosted local Ollama.
5. **Specs go stale.** Cached extractions become outdated when upstream changes. §4.12 re-ingest flow with diff view is mandatory in MVP.
6. **Self-host vs SaaS** — decided: **MVP — native macOS only, local**; SaaS is out of scope.
7. **Naming.** Is "CORE" final or a working name? Domain/trademark should be checked before any logo work.
8. **PII in audit logs.** Card payloads may contain user data. §4.6+ per-Source `log_payloads` toggle, default `false`, with a PII warning.
9. **OAuth 2.0 flows in the wild.** Some IdPs do not support PKCE (rare) or have non-standard redirect requirements. Mitigation: §9 v1.0 — additional flows (client_credentials, device_authorization).
10. **Bundle migration in v1.1.** Forward-compat policy: schema is versioned, migrators have fixture tests, refuse-with-message for future versions.

---

## 11. Assumptions to review

Let us know if anything diverges from intent:

- **"Base auth"** from the brief = app login (optional Touch ID / passcode), not HTTP Basic for upstream APIs. The latter is still supported as one of the credential types for a Source (§4.3).
- **Aggregating Jira/ClickUp/Sheets** is *an example scenario* the platform should support: the user adds three Sources and pins the task-listing actions of each onto a single dashboard. There is no dedicated connector code or unified `TaskItem` schema in MVP.
- **"Push link to Swagger"** = the user pastes a URL and CORE imports it. Not the reverse (CORE publishing a spec).
- **Text documentation import uses an LLM** — there is no realistic alternative. This adds an external dependency and extraction costs (§4.9 budget cap, §4.13 cost preview).
- **MVP is native macOS only.** Cross-platform — in v2.0.
- **One CORE account = one macOS user in MVP.** Multi-account is unsupported.
- **Markdown export ≠ full configuration.** Round-trip portability — only via `.corebundle` in v1.1.
