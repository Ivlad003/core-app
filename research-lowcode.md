# Competitive research on low-code platforms — pain points for CORE

> Scope: Retool, ToolJet, Appsmith, Budibase, Internal.io, n8n. Focus — recurring complaints likely to hit CORE as well.

## 1. Per-tool — top complaints

### Retool
1. **Cyclic dependencies and hidden chaining "magic"** — false-positive "Dependency cycle" when reading a query's `error` inside its own failure handler ([forum #8405](https://community.retool.com/t/how-do-i-reference-a-querys-error-inside-of-the-querys-failure-handler-without-causing-a-dependency-cycle/8405), [#21390](https://community.retool.com/t/chaining-queries-has-unexpected-ux/21390), [#17479](https://community.retool.com/t/circular-dependency-errors-2/17479)).
2. **`oneOf` in JSON Schema Form does not replace data** when switching branches — the payload "merges" both variants ([forum #26857](https://community.retool.com/t/unexpected-behaviour-with-retool-json-schema-form-component-oneof-property-in-form-data-not-being-replaced/26857)).
3. **The 12-column grid is cramped**, components cannot be moved within a Repeatable Container; the editor lags on large apps ([#5609](https://community.retool.com/t/ideas-for-a-more-granular-layout-grid-aka-more-columns/5609), [#31698](https://community.retool.com/t/cannot-resize-or-move-components-within-a-repeatable-container-list-view/31698)).
4. **5x price jump Team→Business**, SSO/Git only in Enterprise; self-host lags ([Superblocks](https://www.superblocks.com/blog/retool-reviews)).
5. **Audit log without payload privacy by default** — `HIDE_ALL_HEADERS_IN_AUDIT_LOG_EVENTS` as opt-in env var ([docs](https://docs.retool.com/org-users/guides/monitoring/audit-logs)).

### ToolJet
1. **JSON Schema Forms — a long bug list**: submit event doesn't fire, `disabled`/`visibility` are ignored ([#12679](https://github.com/ToolJet/ToolJet/issues/12679), [#11726](https://github.com/ToolJet/ToolJet/issues/11726)).
2. **JSON schema is unreadable** — users ask for a UI editor instead of raw JSON ([#11993](https://github.com/ToolJet/ToolJet/issues/11993)).
3. **Re-import breaks between versions** — no contract for fallback ([#9990](https://github.com/ToolJet/ToolJet/issues/9990)).
4. **OpenAPI: external `$ref` often fails**, complex `oneOf`/`anyOf` degrade to textarea ([docs](https://docs.tooljet.com/docs/2.50.0-lts/data-sources/openapi/)).
5. **Self-host: when license expires, SSO and audit logs go dark** ([licensing](https://docs.tooljet.ai/docs/tj-setup/licensing/self-hosted/)).

### Appsmith
1. **OAuth refresh massively broken** — 1-hour "expiration" for Google SSO, Salesforce, Dropbox, Microsoft ([#10493](https://github.com/appsmithorg/appsmith/issues/10493), [#23422](https://github.com/appsmithorg/appsmith/issues/23422), [#30239](https://github.com/appsmithorg/appsmith/issues/30239)). The refresh flow "assumes happy path" ([#22475](https://github.com/appsmithorg/appsmith/issues/22475)).
2. **Performance degrades linearly with widget count** — ~10 tables + 100 inputs = freeze ([#34376](https://github.com/appsmithorg/appsmith/issues/34376), [#9532](https://github.com/appsmithorg/appsmith/issues/9532)).
3. **Auto-Layout moved to maintenance mode** (April 2024) — responsive did not deliver ([blog](https://community.appsmith.com/content/blog/shifting-auto-layout-maintenance-mode)).
4. **Custom widgets — top feature request for years** ([#2033](https://github.com/appsmithorg/appsmith/issues/2033), [#13883](https://github.com/appsmithorg/appsmith/issues/13883), [#9628](https://github.com/appsmithorg/appsmith/issues/9628)).
5. **Editor lag** — previously 1500 ms between characters in the property pane ([#4992](https://github.com/appsmithorg/appsmith/issues/4992)).

### Budibase
1. **Relationship columns slow down the entire platform** — N+1 queries on every fetch from CouchDB ([#4253](https://github.com/Budibase/budibase/discussions/4253), [#8331](https://github.com/Budibase/budibase/discussions/8331)).
2. **Simple pages render in 10 s**, dirty bindings/state stack ([#9482](https://github.com/Budibase/budibase/discussions/9482), [#4056](https://github.com/Budibase/budibase/discussions/4056)).
3. **`budibase-client.js` — 15-25 s**, symptoms disappear after daily reboot of containers (smell of a memory leak).
4. **Self-host CE: 20 users, 10 plugins, mandatory call-home** ([#10826](https://github.com/Budibase/budibase/discussions/10826), [#13411](https://github.com/Budibase/budibase/discussions/13411)).
5. **Complex forms "freeze"** ([#9114](https://github.com/Budibase/budibase/discussions/9114)).

### Internal.io
1. **Service shut down** in late 2023, Appsmith ran a migration program ([Appsmith blog](https://www.appsmith.com/blog/a-note-to-internal-users)) — vendor risk as the main lesson.
2. Closed ecosystem, no way out except manual migration.
3. No public issues — everything behind the SaaS wall.

### n8n
1. **OAuth2 refresh breaks on non-standard 403s** (refresh only on 401), does not save the rotated refresh_token (Microsoft Entra) ([#17450](https://github.com/n8n-io/n8n/issues/17450), [#18517](https://github.com/n8n-io/n8n/issues/18517), [#26453](https://github.com/n8n-io/n8n/issues/26453), [#1695](https://github.com/n8n-io/n8n/issues/1695)).
2. **Concurrency in refresh** — parallel items trigger several refreshes at once ([#12742](https://github.com/n8n-io/n8n/issues/12742)).
3. **"Data shape"** — items-vs-single, runs-once-vs-per-item, non-obvious Merge outputs ([Medium](https://medium.com/@connect.hashblock/5-n8n-workflow-mistakes-that-quietly-break-automation-f1a4cfdac8bc)).
4. **Versioning workflows in Git** — conflicts with two-way editing.
5. **AWS Cognito 5-min tokens** break workflows ([#13413](https://github.com/n8n-io/n8n/issues/13413)).

## 2. Pattern Catalog — 10 cross-tool risks

**P1 "oneOf-leaks".** Branches merge into the payload (Retool #26857, ToolJet #12679). Root cause: naive merge instead of replace. **CORE §4.5:** there is a Picker with discriminator, but state reset on switch is not specified. *Mitigation incomplete* — add a rule: state is isolated per branch, fallback to JSON editor when depth > 3.

**P2 "Recursive-schema cliff".** UI generator without cycle detection (ToolJet, JSONForms). **CORE §4.5** has a fallback to JSON editor for recursion — *mitigated*; add fallback-rate telemetry (>20% = generator must be fixed).

**P3 "External `$ref` blackhole".** Cross-file refs silently fail. **CORE §4.1** — explicit warning + recommendation to inline-resolve. *Mitigated as a limitation*; add auto-bundling via `swagger-cli`.

**P4 "OAuth refresh fragility".** Appsmith (10+ issues), n8n (#17450/#18517/#26453). Root: refresh only on 401; rotated refresh_token not saved; concurrency. **CORE §4.3** — proactive refresh ≤30 s before expiry, exactly one reactive attempt, `OAuthCoordinator` actor (no race), upstream revocation. *Strongly mitigated*. **Gap:** add "401 OR 403 with body pattern `invalid_token|token_expired`"; save the rotated refresh_token on every refresh.

**P5 "Performance cliff at 100+ components".** Appsmith #34376, Budibase #4253/#9482. Root: all widgets initialize at once; reactive bindings recompute globally. **CORE §4.5** is silent on virtualization. *Not mitigated* — add: lazy-mount of cards outside the viewport; form state isolated per card (no global dependency graph); soft cap of 200 cards/dashboard.

**P6 "Hidden chaining web".** Retool (forum #21390), n8n. Event-callback chaining without a top-down DAG. **CORE v2.0** has chaining planned — **risky**. Before opening: (1) DAG-edge model `dependsOn[]`, not event listeners; (2) graph viewer; (3) cycle detection at save (not runtime); (4) explicit data-shape contract between nodes — n8n-style items-vs-single is the most common cause of pain.

**P7 "Audit log without privacy by default".** Retool (HIDE-headers as opt-in env), Appsmith (only Business). **CORE §4.6+** does per-Source `log_payloads=false` + 1-hour debug nudge. *Best-in-class mitigation*; add a PII-field mask by `format: email|phone|password` at write time.

**P8 "Re-ingest blast radius".** ToolJet #9990; everyone OpenAPI-based needs a diff (oasdiff). **CORE §4.12** (re-ingest with diff view) + §4.5+ (orphan cards with similarity-ranked rebind picker) — *very well mitigated*. **Risk:** Levenshtein on `path` is weak for semantic renames (`/v1/users/{id}` → `/v2/users/by-id/{id}`); add semantic similarity on `summary` via embeddings (LLM is already available).

**P9 "Self-host degradation".** ToolJet (SSO/Audit shut down), Budibase (20-user/10-plugin caps), Retool (slow releases). **CORE — local desktop without a backend** ⇒ the risk is not relevant in the classic form. **Instead, a new risk:** "macOS-Keychain blocking" if corporate MDM locks access groups. Add to §4.3 a fallback to encrypted file vault with a passphrase-derived key.

**P10 "Plugin starvation".** Appsmith #2033 since 2021, Budibase plugin-cap fight. Root: sandbox security vs flexibility. **CORE** — the spec is silent. *Not mitigated.* Since CORE is a *local* native app, the sandbox problem is weaker; add a roadmap item "JS/TS plugin for custom card-renderer and custom auth-attacher" in v1.2.

## 3. Conclusions

- **Weakest spots in CORE:** P5 (rendering 100+ cards) and P10 (plugins) — the spec is silent on this.
- **Strongest mitigations:** P4 (OAuth, polish 403 detection and rotated refresh), P7 (audit privacy), P8 (re-ingest diff).
- **Riskiest claim in v2.0:** P6 (action chaining) — without a DAG model it will repeat the path of Retool/n8n.
- **"Silent mine":** P2/P1 on recursive schemas and `oneOf` reset; critical to add fallback-rate telemetry.

Sources:
- [Retool Reviews — Superblocks](https://www.superblocks.com/blog/retool-reviews)
- [Retool — chaining queries unexpected UX](https://community.retool.com/t/chaining-queries-has-unexpected-ux/21390)
- [Retool — circular dependency errors](https://community.retool.com/t/circular-dependency-errors-2/17479)
- [Retool — oneOf form-data not replaced](https://community.retool.com/t/unexpected-behaviour-with-retool-json-schema-form-component-oneof-property-in-form-data-not-being-replaced/26857)
- [Retool — granular layout grid](https://community.retool.com/t/ideas-for-a-more-granular-layout-grid-aka-more-columns/5609)
- [Retool docs — audit logs](https://docs.retool.com/org-users/guides/monitoring/audit-logs)
- [ToolJet#12679 JSON Schema Forms bugs](https://github.com/ToolJet/ToolJet/issues/12679)
- [ToolJet#9990 schema validation across versions](https://github.com/ToolJet/ToolJet/issues/9990)
- [ToolJet self-hosted licensing](https://docs.tooljet.ai/docs/tj-setup/licensing/self-hosted/)
- [Appsmith#10493 refresh token broken](https://github.com/appsmithorg/appsmith/issues/10493)
- [Appsmith#22475 OAuth error handling task](https://github.com/appsmithorg/appsmith/issues/22475)
- [Appsmith#34376 perf with many components](https://github.com/appsmithorg/appsmith/issues/34376)
- [Appsmith#2033 custom widget request](https://github.com/appsmithorg/appsmith/issues/2033)
- [Appsmith Auto-Layout maintenance mode](https://community.appsmith.com/content/blog/shifting-auto-layout-maintenance-mode)
- [Budibase #4253 page loading slow](https://github.com/Budibase/budibase/discussions/4253)
- [Budibase #9482 slow modals](https://github.com/Budibase/budibase/discussions/9482)
- [Budibase #10826 plugin limit debate](https://github.com/Budibase/budibase/discussions/10826)
- [n8n#17450 OAuth2 client credentials no refresh](https://github.com/n8n-io/n8n/issues/17450)
- [n8n#18517 non-standard 403 not refreshed](https://github.com/n8n-io/n8n/issues/18517)
- [n8n#26453 Microsoft Outlook refresh fail](https://github.com/n8n-io/n8n/issues/26453)
- [n8n#1695 refresh not saved](https://github.com/n8n-io/n8n/issues/1695)
- [n8n#12742 OAuth2 concurrency](https://github.com/n8n-io/n8n/issues/12742)
- [n8n 5 mistakes Medium](https://medium.com/@connect.hashblock/5-n8n-workflow-mistakes-that-quietly-break-automation-f1a4cfdac8bc)
- [Internal.io shutdown — Appsmith blog](https://www.appsmith.com/blog/a-note-to-internal-users)
- [oasdiff — breaking change detection](https://www.oasdiff.com/)
