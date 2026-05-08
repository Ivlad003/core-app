# Vibe Test Report v0.3 — CORE

> 2026-05-08 · v0.3 (~991 lines) vs v0.2 baseline (11 BLOCKING + 15 DEGRADED)

## VT-1 — Marko, OpenAPI URL

| Q | Status | Evidence |
|---|---|---|
| Q1.1 signup | ✓ | §4.7 lines 337–342, §4.7+ lines 369–385 |
| Q1.2 web-auth in native | ✓ | §4.7 line 335 (cookies/CSRF/IP removed) |
| Q1.3 account | ✓ | §4.7 lines 340–341 (Keychain `com.core.account`) |
| Q2.1 external `$ref` | ✓ | §4.1 line 96 (warning, not in MVP) |
| Q2.2 parser | ✓ | §4.1 line 95 + §7 (Swift OpenAPI Generator) |
| Q2.3 error-states | ✓ | §4.1 line 100 |
| Q3.1 env vs Keychain | ✓ | §4.3 lines 137, 148–155 (Keychain only) |
| Q3.2 test-connection | ✓ | §4.3 lines 170–174 |
| Q4.1 unselected | ✓ | §4.4 line 208 |
| Q4.2 dedup | ✓ | §4.1 line 99 + `serverVariants[]` |
| Q5.1 oneOf UX | ✓ | §4.5 lines 223–224 |
| Q5.2 oneOf body | ✓ | §4.5 line 223 |
| Q6.1 native vs proxy | ✓ | §4.6 lines 256, 299 |
| Q6.2 rate-limit | ✓ | §4.6 line 274 (token-bucket actor) |
| Q6.3 streaming/binary | ✓ | §4.5 lines 232–233, §4.6 lines 280–281 |

## VT-2 — Olena, HTML + OAuth

| Q | Status | Evidence |
|---|---|---|
| Q1.1 AI list | ✓ | §4.9 line 400 |
| Q1.2 multi-provider | ✓ | §4.9 lines 402–403 |
| Q1.3 AI test-connect | ✓ | §4.9+ line 415 |
| Q2.1 crawling | ✓ | §4.13 lines 614–637 |
| Q2.2 section selection | ⚠ | §4.13.2 only per-URL preview; section-toggle after SwiftSoup absent |
| Q2.3 RAM/CPU | ✓ | §5 lines 702–705 |
| Q3.1 token budget | ✓ | §4.2 line 128, §4.9+ line 414, §4.13.2 |
| Q3.2 chunk retry | ✓ | §4.2 line 127 (3× backoff) |
| Q3.3 rejected | ✓ | §4.2 line 126 |
| Q4.1 fields | ✓ | §4.2 line 129 |
| Q4.2 manual add | ✓ | §4.2 line 129 + §4.11.3 line 482 |
| Q4.3 chunk+output | ✓ | §4.2 line 130 (opt-in) |
| Q5.1 redirect URI | ✓ | §4.3 line 161 (`core://oauth/...`) |
| Q5.2 PKCE | ✓ | §4.3 line 159 (S256) |
| Q5.3 refresh-expiry | ✓ | §4.3 line 167 |
| Q5.4 LLM scopes | ✓ | §4.3 line 168 |
| Q6.1 when refresh | ✓ | §4.3 lines 164–166 |
| Q6.2 refresh-fail UX | ✓ | §4.3+ line 201 |
| Q6.3 audit two attempts | ✓ | §4.3+ line 201 |
| Q7.1 re-ingest MVP | ✓ | §4.12 + §9 line 931 |
| Q7.2 orphan | ✓ | §4.5+ lines 236–252 |

## VT-3 — Yuri, Postman + tests

| Q | Status | Evidence |
|---|---|---|
| Q1.1 environments | ✓ | §4.1 line 98 |
| Q1.2 scripts/tests | ✓ | §4.1 line 98 (warning) |
| Q1.3 per-request auth | ✓ | §4.1 line 98 |
| Q2.1 rotation | ✓ | §4.3 lines 176–180 |
| Q2.2 query-param | ✓ | §4.3 line 142 |
| Q3.1 `*.curl` | ✓ | §4.14.2 lines 650–654 |
| Q3.2 format | ✓ | §4.14.2 |
| Q3.3 gating without AI | ✓ | §4.14.3 + §4.9 line 404 |
| Q4.1 chains runtime | ✓ | §4.14.2 (`core-cli run --pipeline`) |
| Q4.2 data-driven | ✗ | §4.14 does not cover CSV/parameterization |
| Q4.3 in-app chaining | ⚠ | §9 line 960 — still v2.0; external via bash closed |
| Q5.1 import-pair | ✓ | §4.8 line 396 |
| Q5.2 examples | ✓ | §4.8 line 392 |
| Q5.3 tests in export | ✓ | §4.8 line 394 |
| Q6.1 macOS-first | ✓ | §5 line 698, §2.2 line 69 |
| Q6.2 Windows runner | ✓ | §4.14.2 (`pipelines/<id>.json`) |

## VT-4 — Ivanna, returning user

| Q | Status | Evidence |
|---|---|---|
| Q1.1 auth-status UI | ✓ | §4.3+ lines 192–199 |
| Q1.2 expired card | ✓ | §4.5 line 216 + §4.3 line 167 |
| Q2.1 re-ingest MVP | ✓ | §4.12 + §9 line 931 |
| Q2.2 stable Action ID | ✓ | §4.12.3 (operationId → method+path → 80% Lev) |
| Q3.1 orphan | ✓ | §4.5+ + §4.12.6 line 583 |
| Q3.2 rename match | ✓ | §4.12.3 |
| Q4.1 audit UI | ✓ | §4.6+ lines 322–329 (⇧⌘L) |
| Q4.2 filters | ✓ | §4.6+ line 325 |
| Q4.3 per-Source toggle | ✓ | §4.6+ line 331 |
| Q5.1 retention UI | ✓ | §4.6+ lines 305–314 (100MB/90d) |
| Q5.2 audit export | ✓ | §4.6+ line 329 (NDJSON/CSV) |
| Q5.3 disk-full | ✓ | §4.6+ lines 316–321 |
| Q6.1 Source cascade | ✓ | §4.11.2/.5/.7 |
| Q6.2 Project delete | ✓ | §4.11.1 + §4.11+ |
| Q6.3 upstream revoke | ✗ | §4.11.7 only local `SecItemDelete`; `revocation_endpoint` absent |
| Q7.1 backup | ⚠ | §4.10 P0: snapshots+crash recovery; `.corebundle` deliberately in v1.1 (line 423) |
| Q7.2 round-trip | ⚠ | §4.8 line 396 — Markdown ≠ round-trip; v1.1 `.corebundle` |

## Roll-up

**Closed: 11 of 11 BLOCKING.** G-B1→§4.6 (254–299) · G-B2→§4.7 (333–368) · G-B3→§4.3 Keychain unification · G-B4→§4.3 OAuth-native (157–168) · G-B5→§4.14 (639–686) · G-B6→§4.5+ (236–252) · G-B7→§4.11 (456–541) · G-B8→§4.10 P0 (deliberate `.corebundle`→v1.1) · G-B9→§4.12 P0 · G-B10→§4.13 · G-B11→§4.6+ disk-full.

**New BLOCKING in v0.3:** none. §4.10 reduces `.corebundle` scope→v1.1 — a documented trade-off, not a gap.

**Residual DEGRADED before implementation:**
1. **Upstream OAuth revoke** (VT-4 Q6.3): add best-effort `revocation_endpoint` POST in §4.11.2 Disconnect/Delete.
2. **Data-driven tests** (VT-3 Q4.2): §4.14 does not cover CSV fixtures — in v1.0 or §2.2 non-goals.
3. **In-app chaining** (VT-3 Q4.3): §9 v2.0 — duplicate in §2.2 MVP non-goals.
4. **Section opt-out after crawl** (VT-2 Q2.2): §4.13.2 add a toggle after SwiftSoup cleanup.
5. **Mac-catastrophe nudge** (VT-4 Q7.1): banner reminder about Markdown export after N days, until `.corebundle` lands in v1.1.

**Verdict:** the spec is **ready for implementation planning**. The web→native drift is eliminated; all 11 BLOCKING items are closed normatively. 5 DEGRADED items — non-blocking, parallel-track / v1.0.
