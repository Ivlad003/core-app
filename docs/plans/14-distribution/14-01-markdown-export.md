# 14-01 Markdown export

> **Status:** ⬜ todo
> **Spec:** §4.8
> **Estimated effort:** 3 hours
> **Depends on:** [13-03 core-cli + Generated tab UI](../13-test-gen/13-03-cli-ui.md)
> **Blocks:** [14-02 Codesign + Sparkle](14-02-codesign-sparkle.md)

## Why
Markdown export — for Confluence / git-tracked docs. Not round-trip-able (that's `.corebundle` in v1.1), but deterministic for clean diffs.

## Acceptance criteria
- [ ] `MarkdownExporter` actor:
  - `export(project: Project, options: ExportOptions) async throws -> URL` — returns a `.zip` file.
- [ ] Bundle structure:
  ```
  <project-name>.zip
  ├── README.md           — overview, list of sources, dashboards
  ├── sources/
  │   ├── <source-name>.md
  │   └── ...
  ├── dashboards/
  │   ├── <dashboard-name>.md
  │   └── ...
  └── generated/          — optional
      ├── tests/
      ├── pipelines/
      └── fixtures/
  ```
- [ ] **README.md**:
  - Project name, created date.
  - Stats (N sources, M actions, K dashboards).
  - TOC links to sources/ and dashboards/.
- [ ] **sources/<name>.md**:
  - Authentication method (no secrets — only kind).
  - All selected Actions as parameter tables.
  - Request/response examples from schema (deterministic, not from audit history).
- [ ] **dashboards/<name>.md**:
  - List of cards with position (x, y, w, h).
  - Per-card link to Action in sources/<>.md.
- [ ] **Determinism**:
  - Sort keys alphabetically.
  - ISO 8601 dates.
  - Stable line endings (LF).
  - Friendly diff-able output.
- [ ] UI: `File → Export Documentation…` (`⇧⌘E`) → `NSSavePanel` → progress.

## Implementation notes
- ZIP — `Compression.framework` + a simple ZIP archiver (or `swift-zip` SPM).
- Examples from schema — generate sample value via JSON-Schema sample-generator (similar to OpenAPI examples).

## Tests required
- [ ] Unit: deterministic — same input → same output bytes.
- [ ] Unit: secrets never appear in the output markdown (test with a real bearer credential).
- [ ] Snapshot: sample export for Petstore project.

## Definition of done
- [ ] All AC passed
- [ ] Export works for a project with 50+ Actions

---

← Previous: [13-03 core-cli + Generated tab UI](../13-test-gen/13-03-cli-ui.md) | ↑ [Index](../README.md) | Next: [14-02 Codesign + Sparkle →](14-02-codesign-sparkle.md)
