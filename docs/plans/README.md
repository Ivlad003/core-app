# CORE — Implementation Plan Index

> **Generated from:** [main.spec.md](../../main.spec.md) v0.4 + [predicted-issues.md](../../predicted-issues.md)
> **Granularity:** C (fine-grained, ~3–4 hours per task)
> **Number of tasks:** **66** (MVP: 58, Future: 8)
> **Estimated MVP duration:** 10–12 weeks for a team of 1–2 engineers

This folder is the complete implementation plan for CORE. Each file = one task with acceptance criteria, tests, definition of done, and Prev/Next navigation.

---

## How to read

1. **First time:** follow the `Happy path` linearly (below). Each file ends with a `Next →` link.
2. **Implementation:** pick a task with status `⬜ todo`, set it to `🚧 in_progress`, complete it, set to `✅ done`, follow the `Next →` link.
3. **Backward dependencies:** if you get stuck — check `Depends on` — the previous task may not have been completed correctly.
4. **Spec-anchor:** every task references `§X.Y` in `main.spec.md` — that's the source of truth.

---

## Dependency graph (high-level)

```mermaid
graph LR
  F[00 Foundations] --> A[01 App shell]
  A --> AI[02 AI providers]
  AI --> SI[03 Structured import]
  SI --> LE[04 LLM extraction]
  LE --> AU[05 Auth]
  AU --> AS[06 Action selection]
  AS --> CD[07 Cards & Dashboard]
  CD --> EX[08 Execution]
  EX --> AD[09 Audit]
  AD --> LF[10 Lifecycle]
  LF --> RI[11 Re-ingest]
  RI --> PS[12 Persistence]
  PS --> TG[13 Test gen]
  TG --> DI[14 Distribution]
  DI --> FU[99 Future]
```

Within each phase — a linear sequence. Some tasks can be parallelized (indicated in `Depends on`).

---

## Happy path (linear reading order)

### Phase 00 — Foundations (5 tasks)
- [00-01 Project setup](00-foundations/00-01-project-setup.md)
- [00-02 SwiftData base + VersionedSchema](00-foundations/00-02-swiftdata-versioned.md)
- [00-03 Privacy logger (OSLog)](00-foundations/00-03-privacy-logger.md)
- [00-04 Keychain wrapper](00-foundations/00-04-keychain-wrapper.md)
- [00-05 CI / lint setup](00-foundations/00-05-ci-lint.md)

### Phase 01 — App shell & first run (4 tasks)
- [01-01 App lifecycle + main window](01-app-shell/01-01-app-lifecycle.md)
- [01-02 Welcome window + signup](01-app-shell/01-02-welcome-signup.md)
- [01-03 Optional passcode + Touch ID](01-app-shell/01-03-passcode-touchid.md)
- [01-04 Settings shell](01-app-shell/01-04-settings-shell.md)

### Phase 02 — AI providers (4 tasks)
- [02-01 AISettings + provider abstraction](02-ai-providers/02-01-provider-abstraction.md)
- [02-02 Provider settings UI](02-ai-providers/02-02-settings-ui.md)
- [02-03 Test connection + model picker](02-ai-providers/02-03-test-connection.md)
- [02-04 Monthly budget tracker](02-ai-providers/02-04-budget-tracker.md)

### Phase 03 — Structured import (4 tasks)
- [03-01 Source model + persistence](03-structured-import/03-01-source-model.md)
- [03-02 OpenAPI parser](03-structured-import/03-02-openapi-parser.md)
- [03-03 Postman parser](03-structured-import/03-03-postman-parser.md)
- [03-04 Source create flow UI](03-structured-import/03-04-source-create-ui.md)

### Phase 04 — LLM extraction (5 tasks)
- [04-01 LLM provider + secret-scrub](04-llm-extraction/04-01-llm-secret-scrub.md)
- [04-02 HTML normalize + chunking](04-llm-extraction/04-02-html-chunking.md)
- [04-03 Extraction + provenance](04-llm-extraction/04-03-extraction-provenance.md)
- [04-04 Review screen UI](04-llm-extraction/04-04-review-screen.md)
- [04-05 URL crawler + section picker](04-llm-extraction/04-05-crawler-sections.md)

### Phase 05 — Auth (6 tasks)
- [05-01 API-key + Basic + Bearer + Custom](05-auth/05-01-simple-auth.md)
- [05-02 OAuth PKCE + ASWebAuthenticationSession](05-auth/05-02-oauth-pkce.md)
- [05-03 Universal Links + anti-hijack](05-auth/05-03-universal-links.md)
- [05-04 Refresh-mutex + rotation + wake](05-auth/05-04-refresh-coordinator.md)
- [05-05 Test connection auto-pick](05-auth/05-05-test-connection.md)
- [05-06 Rotation + revocation](05-auth/05-06-rotation-revocation.md)

### Phase 06 — Action selection (1 task)
- [06-01 Action picker UI](06-action-selection/06-01-action-picker.md)

### Phase 07 — Cards & Dashboard (5 tasks)
- [07-01 Grid layout + lazy-mount](07-cards/07-01-grid-lazy.md)
- [07-02 Form primitives + debounce](07-cards/07-02-form-primitives.md)
- [07-03 Form complex (array/object/oneOf)](07-cards/07-03-form-complex.md)
- [07-04 Form binary + JSON-fallback](07-cards/07-04-form-binary.md)
- [07-05 Multi-dashboard + display overrides](07-cards/07-05-multi-dashboard.md)

### Phase 08 — Execution engine (4 tasks)
- [08-01 ExecutionEngine actor + URLSession](08-execution/08-01-engine-actor.md)
- [08-02 Pipeline + credentials + rate-limit + cancel](08-execution/08-02-pipeline.md)
- [08-03 Streaming SSE/chunked](08-execution/08-03-streaming.md)
- [08-04 Binary download + errors](08-execution/08-04-binary-errors.md)

### Phase 09 — Audit (4 tasks)
- [09-01 Audit store + logger + redact](09-audit/09-01-store-logger.md)
- [09-02 Retention + disk-full](09-audit/09-02-retention.md)
- [09-03 UI three-pane + filters](09-audit/09-03-ui-filters.md)
- [09-04 Export + debug-nudge](09-audit/09-04-export-nudge.md)

### Phase 10 — Lifecycle (4 tasks)
- [10-01 Project CRUD + delete confirmation](10-lifecycle/10-01-project-crud.md)
- [10-02 Source disconnect/delete cascade](10-lifecycle/10-02-source-cascade.md)
- [10-03 Card lifecycle + manual Action](10-lifecycle/10-03-card-action-manual.md)
- [10-04 Orphan cards + Trash](10-lifecycle/10-04-orphan-trash.md)

### Phase 11 — Re-ingest (3 tasks)
- [11-01 Pipeline + matching](11-reingest/11-01-pipeline-matching.md)
- [11-02 Transactional apply](11-reingest/11-02-transactional-apply.md)
- [11-03 Diff UI sheet](11-reingest/11-03-diff-ui.md)

### Phase 12 — Persistence (3 tasks)
- [12-01 Auto-save + ⌘S + indicator](12-persistence/12-01-autosave.md)
- [12-02 Snapshots + crash recovery](12-persistence/12-02-snapshots.md)
- [12-03 Cross-machine fallback UX](12-persistence/12-03-cross-machine.md)

### Phase 13 — Test/pipeline gen (3 tasks)
- [13-01 Curl + CSV deterministic](13-test-gen/13-01-curl-csv.md)
- [13-02 Pipeline LLM (sh + json)](13-test-gen/13-02-pipeline-llm.md)
- [13-03 core-cli stub + Generated tab UI](13-test-gen/13-03-cli-ui.md)

### Phase 14 — Markdown export & distribution (3 tasks)
- [14-01 Markdown export](14-distribution/14-01-markdown-export.md)
- [14-02 Code sign + notarize + Sparkle](14-distribution/14-02-codesign-sparkle.md)
- [14-03 .dmg + release checklist](14-distribution/14-03-dmg-release.md)

### Phase 99 — Future (post-MVP, 8 tasks)
- [99-01 .corebundle format + crypto](99-future/99-01-corebundle.md) (v1.1)
- [99-02 Template Gallery](99-future/99-02-templates.md) (v1.1)
- [99-03 iCloud Drive sync](99-future/99-03-icloud.md) (v1.1)
- [99-04 Mac App Store distribution](99-future/99-04-mas.md) (v1.2)
- [99-05 Plugin API](99-future/99-05-plugin-api.md) (v1.2)
- [99-06 AI Agent Layer preview](99-future/99-06-ai-agent.md) (v1.2)
- [99-07 Cross-platform (Tauri/Swift)](99-future/99-07-cross-platform.md) (v2.0)
- [99-08 Action chaining DAG](99-future/99-08-chaining-dag.md) (v2.0)

---

## Status legend

- ⬜ todo — not started
- 🚧 in_progress — actively being worked on
- 🔍 review — done, awaiting review
- ✅ done — merged
- ❌ blocked — see comments in task file

---

## Per-task SDLC workflow

**Every task in this plan must complete the full SDLC loop below before being marked ✅ done.** No shortcuts. Mark each step as you go; if any step fails, return to the implementation step and iterate.

### The loop

```
┌─ pick task ─────────────────────────────────────────────────────────┐
│  Open task file → set Status: 🚧 in_progress → update README        │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─ implement ─────────────────────────────────────────────────────────┐
│  Write code that satisfies all Acceptance criteria.                 │
│  Use the appropriate skill/agent (e.g. swiftui-patterns,            │
│  swift-protocol-di-testing, foundation-models-on-device).           │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─ lint + format ─────────────────────────────────────────────────────┐
│  swiftlint lint --strict   ✓                                        │
│  swift-format lint -r .    ✓                                        │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─ tests ─────────────────────────────────────────────────────────────┐
│  swift test (unit + integration)                ✓                   │
│  xcodebuild test -scheme COREUITests (UI)       ✓ where applicable  │
│  Coverage ≥ task's stated minimum                ✓                   │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─ build ─────────────────────────────────────────────────────────────┐
│  xcodebuild build -scheme CORE -destination 'generic/platform=macOS'│
│  Zero warnings (or warnings explicitly justified in PR description) │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─ accessibility + smoke + perf ──────────────────────────────────────┐
│  • VoiceOver: every new control has a label and is keyboard-reach.  │
│  • Manual smoke: launch app, walk the affected user flow once.      │
│  • Perf (UI tasks only): verify the relevant NFR row in §5 still    │
│    holds (e.g. 100 cards @ 60 FPS for §4.5 work).                   │
│  • Localization: any new user-facing string is wrapped for L10n     │
│    (no inline literals leaked into views).                          │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─ code review ─────────────────────────────────────┐                 │
│  Run Skill `superpowers:requesting-code-review`   │ ◀──┐ if review  │
│  OR dispatch Agent `code-reviewer` on the diff    │    │ surfaces   │
│  (auth/Keychain/OAuth tasks: ALSO run             │    │ a code fix:│
│  `everything-claude-code:security-review`).       │    │ go back to │
│  Address every BLOCKING and DEGRADED finding.     │    │ implement, │
│  Cross-check `predicted-issues.md` for fixes      │    │ re-verify  │
│  whose patterns this task touches.                │    │ ONLY the   │
└──────────────────────────────┬────────────────────┘    │ stages the │
                               │                         │ fix could  │
                               │      ─── re-loop ───────┘ break, then│
                               │                            re-review.│
                               ▼
┌─ commit ────────────────────────────────────────────────────────────┐
│  One logical task = one merged commit on `main`. Day-to-day on the  │
│  task branch you may keep a tight red-green-refactor chain (TDD     │
│  provenance) — squash on merge to keep `main` linear.               │
│  Use Skill `commit-work`. Subject imperative ≤72 chars; body cites  │
│  task ID NN-MM and §X.Y. NEVER amend; if hooks fail, new commit.    │
│  If implementation diverged from spec → update §X.Y in              │
│  `main.spec.md` in the SAME commit/squash.                          │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─ push ──────────────────────────────────────────────────────────────┐
│  git push origin HEAD  (current branch — never force-push to main)  │
│  Don't BLOCK on CI green — keep working. But if CI goes red, treat  │
│  the task as ❌ blocked until fixed; do not start the next task.    │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─ update tracking ───────────────────────────────────────────────────┐
│  Edit this README: dashboard row +1 done / −1 todo for the phase.   │
│  Edit task file: Status: ✅ done.                                   │
└──────────────────────────────┬──────────────────────────────────────┘
                               ▼
┌─ next task ─────────────────────────────────────────────────────────┐
│  Open the `Next →` link in the just-completed task file.            │
│  Operational note (not a done-gate): `/clear` between phases,       │
│  `/compact` within a phase if the next task is closely coupled.     │
│  Repeat the loop.                                                   │
└─────────────────────────────────────────────────────────────────────┘
```

### SDLC checklist (paste into every task PR description)

```markdown
- [ ] All Acceptance criteria implemented
- [ ] Lint + format clean (swiftlint + swift-format strict)
- [ ] Unit + integration tests added/updated and green
- [ ] Coverage ≥ 80% on touched files (or task-specific override stated in the file)
- [ ] Build green: `xcodebuild build -scheme CORE -destination 'generic/platform=macOS'`
- [ ] Accessibility: VoiceOver labels + keyboard reach on every new control
- [ ] Manual smoke: launched app, walked affected flow once
- [ ] Performance: verified relevant §5 NFR row (UI tasks only)
- [ ] Localization: no leaked inline strings (UI tasks only)
- [ ] Code-review skill/agent invoked; all BLOCKING + DEGRADED findings addressed
- [ ] Auth/Keychain/OAuth touched? `security-review` skill invoked too
- [ ] `predicted-issues.md` cross-checked for patterns this task touches
- [ ] Spec drift? `main.spec.md` §X.Y updated in the same commit
- [ ] Atomic commit (or squashed task branch) pushed to current branch
- [ ] CI status checked (BLOCK only if red — see workflow above)
- [ ] README dashboard updated (+1 done for this phase)
- [ ] Task file Status set to ✅ done
```

### Skills to reach for during the loop

| Stage | Skill / Agent |
|---|---|
| Implement (Swift/SwiftUI) | `everything-claude-code:swiftui-patterns`, `everything-claude-code:swift-actor-persistence`, `everything-claude-code:swift-concurrency-6-2`, `everything-claude-code:swift-protocol-di-testing` |
| Implement (TDD) | `superpowers:test-driven-development`, `everything-claude-code:tdd-workflow` |
| Tests | `oh-my-claudecode:test-engineer`, `unit-testing:test-automator` |
| Code review | `superpowers:requesting-code-review`, `everything-claude-code:code-reviewer`, `oh-my-claudecode:code-reviewer` |
| Security review (auth/Keychain/OAuth tasks) | `everything-claude-code:security-review`, `oh-my-claudecode:security-reviewer` |
| Debugging (when tests fail) | `superpowers:systematic-debugging`, `superpowers:root-cause-tracing`, `oh-my-claudecode:debugger` |
| Verification before marking done | `superpowers:verification-before-completion`, `oh-my-claudecode:verifier` |
| Commit | `commit-work` (built-in skill) |
| If a task gets large | `superpowers:writing-plans`, `superpowers:executing-plans` |

### Branching policy

- **One short-lived branch per task** (`task/NN-MM-slug`) — keep PRs small and reviewable.
- Merge to `main` via squash-merge (one commit per task on `main`); keep TDD red-green-refactor history on the task branch if it helps you, throw it away on merge.
- `git push --force-with-lease` permitted on **task branches only**, never on `main`.
- Never push directly to `main` (always via PR/merge), regardless of file count — the cost of a PR for a 1-file change is ~30 sec; the cost of skipping review is unbounded.
- `git push --force` (no `-with-lease`) is **forbidden** unless the user explicitly requests it.

### Failure modes — escalation

- **Tests flake:** invoke `superpowers:condition-based-waiting`; if still flaky, mark task `❌ blocked` and file follow-up.
- **Build broken by upstream framework change:** invoke `everything-claude-code:build-error-resolver` or `oh-my-claudecode:debugger`.
- **Code review surfaces architectural concern:** stop, run `everything-claude-code:architect`, update `main.spec.md`, file new tasks if scope grows.
- **Cannot finish in 3–4h budget:** split into sub-tasks, update dependency graph, document in task file.

---

## Status dashboard

| Phase | Tasks | Done | In progress | Todo |
|---|---|---|---|---|
| 00 Foundations | 5 | 5 | 0 | 0 |
| 01 App shell | 4 | 4 | 0 | 0 |
| 02 AI providers | 4 | 4 | 0 | 0 |
| 03 Structured import | 4 | 4 | 0 | 0 |
| 04 LLM extraction | 5 | 5 | 0 | 0 |
| 05 Auth | 6 | 6 | 0 | 0 |
| 06 Action selection | 1 | 1 | 0 | 0 |
| 07 Cards | 5 | 5 | 0 | 0 |
| 08 Execution | 4 | 4 | 0 | 0 |
| 09 Audit | 4 | 4 | 0 | 0 |
| 10 Lifecycle | 4 | 4 | 0 | 0 |
| 11 Re-ingest | 3 | 3 | 0 | 0 |
| 12 Persistence | 3 | 3 | 0 | 0 |
| 13 Test gen | 3 | 3 | 0 | 0 |
| 14 Distribution | 3 | 3 | 0 | 0 |
| 99 Future | 8 | 0 | 0 | 8 | (post-MVP)
| **Total** | **66** | **62** | **0** | **4** |

---

## Task file template

Every task file follows this skeleton:

```markdown
# NN-MM Title

> **Status:** ⬜ todo
> **Spec:** §X.Y of [main.spec.md](../../../main.spec.md)
> **Estimated effort:** 3–4 hours
> **Depends on:** [prev](../prev-phase/prev-task.md)
> **Blocks:** [next](../next-phase/next-task.md)

## Why
1–2 sentences on purpose.

## Acceptance criteria
- [ ] Item 1
- [ ] Item 2

## Implementation notes
- Apple frameworks / patterns
- Key research-driven gotchas

## Tests required
- [ ] Unit / Integration / UI

## Definition of done
- [ ] All AC pass + tests green + spec link verified
- [ ] **Full SDLC loop completed** (see `Per-task SDLC workflow` above): lint → tests → build → review → commit → push → CI green → dashboard updated → session compacted

← Previous | ↑ Index | Next →
```

---

## First task

**▶ Start here:** [00-01 Project setup](00-foundations/00-01-project-setup.md)
