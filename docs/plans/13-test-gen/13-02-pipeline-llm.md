# 13-02 Pipeline LLM (sh + json)

> **Status:** ✅ done
> **Spec:** §4.14.2 pipelines, §4.14.3 LLM strategy
> **Estimated effort:** 4 hours
> **Depends on:** [13-01 Curl + CSV deterministic](13-01-curl-csv.md)
> **Blocks:** [13-03 core-cli + Generated tab UI](13-03-cli-ui.md)

## Why
Pipelines — multi-step CRUD (login → create → read → delete). LLM-driven, because it requires semantic understanding of dependencies.

## Acceptance criteria
- [ ] `PipelineGenerator` actor:
  - `generate(actions: [Action], userIntent: String?) async throws -> PipelineArtifact`
  - Uses AI provider from §4.9 (test-gen feature override).
- [ ] LLM prompt: "Given these N actions and user intent (optional), generate a CRUD pipeline that creates → reads → updates → deletes test data, threading IDs from one step to the next."
- [ ] LLM output: structured JSON with steps:
  ```json
  {
    "steps": [
      {
        "actionId": "uuid",
        "displayName": "Create user",
        "inputBindings": {"email": "$USER_EMAIL"},
        "outputCapture": {"USER_ID": ".id"}
      },
      ...
    ]
  }
  ```
- [ ] `PipelineArtifact` will generate:
  - `pipelines/<id>.json` — structured contract.
  - `pipelines/<id>.sh` — bash script with `jq` for extraction.
- [ ] **Budget gate**: pre-flight cost via BudgetTracker (02-04).
- [ ] **Empty AI provider**: "Generate pipeline" button disabled with tooltip "Configure AI provider…".
- [ ] **Regen detection**: if the underlying Action changed (via 11-x re-ingest) → `PipelineArtifact.isStale = true`. UI badge "Stale" + "Regenerate" button.

## Implementation notes
- Pipeline.sh template generates valid bash with proper escaping; test on macOS bash 3.2 + zsh.
- Don't run the pipeline yourself in CORE — that's CI's role; CORE only generates.

## Tests required
- [ ] Unit: pipeline.json schema validates.
- [ ] Unit: stale-detection after Action change.
- [ ] Integration: real OpenAI request with 5 actions → produces a working pipeline.

## Definition of done
- [ ] All AC passed
- [ ] Generated pipeline.sh executes successfully on a test fixture

---

← Previous: [13-01 Curl + CSV deterministic](13-01-curl-csv.md) | ↑ [Index](../README.md) | Next: [13-03 core-cli + Generated tab UI →](13-03-cli-ui.md)
