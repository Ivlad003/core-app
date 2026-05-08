# 00-02 SwiftData base + VersionedSchema

> **Status:** ⬜ todo
> **Spec:** §8, §8.1 of [main.spec.md](../../../main.spec.md)
> **Estimated effort:** 3–4 hours
> **Depends on:** [00-01 Project setup](00-01-project-setup.md)
> **Blocks:** [00-03 Privacy logger](00-03-privacy-logger.md)

## Why
The SwiftData store is the foundation for all Project/Source/Action/Card entities. Without `VersionedSchema`, migrating across >10k Action rows corrupts the store (research G-P4).

## Acceptance criteria
- [ ] `Schema.swift` — registration of all `@Model` entities from §8 (User, AISettings, AIProvider, Project, Source, Credential, Action, Dashboard, Card, GeneratedArtifact). Audit — separate SQLite store (see 09-01).
- [ ] `SchemaV1: VersionedSchema` with all models.
- [ ] `MigrationPlan: SchemaMigrationPlan` — initial, with an empty chain.
- [ ] `ModelContainer` is created in `App` with configuration `SchemaConfiguration(url: ...)` pointing to `~/Library/Application Support/CORE/store.sqlite`.
- [ ] `MigrationCoordinator.swift` — wrapper that: (a) makes a `pre-migration-<from>-to-<to>.sqlite.gz` snapshot before migration; (b) performs migration in a sandbox copy; (c) atomic swap via `FileManager.replaceItem`.
- [ ] Failure-mode: if migration fails → original store untouched, banner "Failed to update schema".

## Implementation notes
- `@Attribute(.ephemeral)` for fields that must live only in Keychain (referenced).
- Large fields (`requestSchema`, `responseSchema`, `parsedPayload`) — `Data` with JSONEncoder; do not add computed properties to `@Model`.
- `kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly` matters even for the SwiftData store path — the store is accessible after the first macOS unlock (default).
- Don't put Audit in the main `ModelContainer` — log rotation would block the UI.

## Tests required
- [ ] Unit: create/update/delete Project + cascade to Sources.
- [ ] Migration test: create a fixture store with SchemaV1, add SchemaV2 with a new field, verify that the migration succeeds and a pre-migration snapshot is created.
- [ ] Migration failure test: simulate a failure (e.g., impossible type conversion) → rollback works.

## Definition of done
- [ ] All AC passed
- [ ] Documentation `docs/plans/00-foundations/migration-policy.md` (optional, if you prefer it separate)
- [ ] CI runs migration tests

---

← Previous: [00-01 Project setup](00-01-project-setup.md) | ↑ [Index](../README.md) | Next: [00-03 Privacy logger →](00-03-privacy-logger.md)
