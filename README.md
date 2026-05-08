# CORE

> Turn any REST API documentation into a curated dashboard of cards.

CORE is a native macOS SwiftUI application that ingests OpenAPI / Postman specs **or** unstructured text/HTML documentation (via LLM extraction), lets you pick the endpoints you actually use, and renders each one as a schema-driven card with a typed form, an Execute button, and a result panel — all running through native `URLSession` (no proxy, no CORS, no browser).

## Status

📋 **Specification + plan only — no code yet.** Implementation starts at [`docs/plans/00-foundations/00-01-project-setup.md`](docs/plans/00-foundations/00-01-project-setup.md).

| Document | Purpose |
|---|---|
| [main.spec.md](main.spec.md) | Full functional + non-functional spec (v0.4, ~1160 lines) |
| [docs/plans/README.md](docs/plans/README.md) | 66-task implementation plan with mermaid DAG, SDLC workflow, status dashboard |
| [predicted-issues.md](predicted-issues.md) | 20 known risks with mitigations, sourced from competitor research |
| [vibe-test-report.md](vibe-test-report.md) | Pre-impl spec validation across 4 user scenarios |
| [research-*.md](.) | 5 competitive research reports (API clients, low-code, LLM extraction, OAuth, macOS distribution) |

## Highlights from the spec

- **Native macOS, no server.** SwiftUI, SwiftData, Apple Keychain. Zero CORS, zero proxy.
- **Three import paths.** OpenAPI URL, Postman collection, or unstructured text/HTML via LLM (provider-agnostic — OpenAI, Anthropic, Ollama).
- **OAuth 2.0 with PKCE.** Universal Links primary, custom URL scheme fallback, per-Source refresh-mutex, atomic refresh-token rotation, wake-from-sleep proactive refresh.
- **Lazy-mount dashboards.** 100+ cards at 60 FPS scroll; soft cap 300/dashboard.
- **Audit log, retention, redact pipeline.** Per-Source `log_payloads` toggle, debug-nudge on errors, NDJSON/CSV export.
- **Test + pipeline generation.** Deterministic curl + LLM-driven CRUD pipelines + CSV fixtures, runnable via `core-cli`.
- **AI Agent Layer (v1.2 preview).** Cards exposed as function-calling tools — chat-with-API over your own dashboards.

## Branches

- `main` — protected; squash-merge from task branches only.
- `develop` — integration branch for in-flight phases.

## Contributing

0. Run `./scripts/bootstrap.sh` (once) to generate the Xcode project and resolve Swift packages. This requires `xcodegen` and a compatible Swift toolchain; see `docs/plans/00-foundations/00-01-project-setup.md` for details.
1. Pick a task from [`docs/plans/`](docs/plans/) with status `⬜ todo`.
2. Branch off `develop`: `task/NN-MM-slug`.
3. Follow the [Per-task SDLC workflow](docs/plans/README.md#per-task-sdlc-workflow): implement → lint → tests → build → a11y/smoke/perf → code review → commit → push.
4. Open a PR to `develop`.

## License

TBD.
