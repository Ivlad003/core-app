# 13-03 core-cli stub + Generated tab UI

> **Status:** ✅ done
> **Spec:** §4.14 (CLI + UI)
> **Spec:** §4.14 CLI/headless mode, §4.14.4 storage and UI
> **Estimated effort:** 3 hours
> **Depends on:** [13-02 Pipeline LLM](13-02-pipeline-llm.md)
> **Blocks:** [14-01 Markdown export](../14-distribution/14-01-markdown-export.md)

## Why
`core-cli` — entry-point for CI / headless. In MVP — a minimal stub just for running generated curls/pipelines (full bundle support — v1.1).

## Acceptance criteria
- [ ] `core-cli` — separate target in Xcode, `Contents/MacOS/core-cli` inside the `.app` bundle.
- [ ] CLI commands (MVP):
  - `core-cli run --tests <path-to-curl> [--env-file ...]` — run single curl.
  - `core-cli run --pipeline <path-to-json> [--env-file ...]` — run pipeline.
  - `core-cli version` — version info.
  - `core-cli --help` — usage.
- [ ] **Env file format**: KEY=VALUE per line (dotenv-compatible).
- [ ] **Exit codes**: 0=success, 1=user error, 2=runtime error, 3=auth error.
- [ ] **No GUI dependencies** in the CLI target — separate module, only `Foundation` + our network/parser/cli core.

- [ ] **Generated tab UI** in MainWindow:
  - Tab "Generated" (next to dashboard tabs).
  - Subsections: "Curl tests", "CSV fixtures", "Pipelines".
  - List of artifacts with file size + timestamp + isStale badge.
  - Per-row buttons: "Reveal in Finder", "Copy as command" (clipboard), "Open in editor", "Regenerate" (if stale), "Delete".
  - Toolbar: "Generate from selection" — opens picker, allows multi-select Actions.

## Implementation notes
- CLI bundle distribution: shipped as a separate binary inside `.app` (Contents/MacOS/), accessible via absolute path or symlink.
- Document the symlink approach in the readme: `sudo ln -s /Applications/CORE.app/Contents/MacOS/core-cli /usr/local/bin/core-cli`.
- Generated tab — reactively listens to filesystem changes in `Project.generatedArtifactsDir` via `DispatchSourceFileSystemObject` or polling.

## Tests required
- [ ] Unit: env-file parser handles quoted values, comments.
- [ ] Integration: run curl through CLI with a real backend.
- [ ] UI test: generated tab updates after generate.

## Definition of done
- [ ] All AC passed
- [ ] CLI binary signed and accessible in `.app`

---

← Previous: [13-02 Pipeline LLM](13-02-pipeline-llm.md) | ↑ [Index](../README.md) | Next: [14-01 Markdown export →](../14-distribution/14-01-markdown-export.md)
