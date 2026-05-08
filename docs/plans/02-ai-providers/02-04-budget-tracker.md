# 02-04 Monthly budget tracker

> **Status:** ⬜ todo
> **Spec:** §4.9 (budget cap), §10 risk #4 (token costs)
> **Estimated effort:** 3 hours
> **Depends on:** [02-03 Test connection](02-03-test-connection.md)
> **Blocks:** [03-01 Source model](../03-structured-import/03-01-source-model.md)

## Why
Parsing LLM docs is expensive (research: Mintlify free-tier rage-quits). Without hard caps the user gets a shock bill.

## Acceptance criteria
- [ ] `BudgetTracker` — actor:
  - `record(provider: UUID, feature: AIFeature, costUsd: Double, tokens: TokenUsage)` — writes to SwiftData `AIUsageRecord`.
  - `currentMonthSpend(provider: UUID) -> Double`
  - `wouldExceedBudget(provider: UUID, additionalCostUsd: Double) -> BudgetState`  — `.ok | .warning(80%) | .blocked(100%)`
- [ ] `AIUsageRecord` (SwiftData) fields: `id`, `providerId`, `feature` (parsing/test_gen/agent_chat), `costUsd`, `promptTokens`, `completionTokens`, `timestamp`.
- [ ] Before every LLM call — check `wouldExceedBudget`. If `.blocked` — abort with the alert "Monthly budget exhausted. Increase in Settings → AI".
- [ ] Upon reaching 80% — toast "80% of budget used" (once per month).
- [ ] UI in Settings → AI: progress bar per provider, current $ / budget, breakdown by feature.
- [ ] Counter reset — on the 1st of the month in local TZ; historical records are kept until §4.6+ retention (90 days).

## Implementation notes
- Pre-flight estimate (§4.13): use the `AIProviderPricing` table from 02-01.
- `feature` was added per §4.15 architectural prep — agent_chat reserves its own budget.
- AIUsageRecord — separate SQLite table or part of the main store? The main one is better — less overhead.

## Tests required
- [ ] Unit: record + query returns the correct sum per month.
- [ ] Unit: `wouldExceedBudget` correctly returns warning/blocked.
- [ ] Integration: simulate 100 records over a month — query <50ms.

## Definition of done
- [ ] All AC passed
- [ ] UI in Settings shows real data

---

← Previous: [02-03 Test connection](02-03-test-connection.md) | ↑ [Index](../README.md) | Next: [03-01 Source model →](../03-structured-import/03-01-source-model.md)
