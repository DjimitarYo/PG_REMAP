# Posting Group Remap (repo PG_REMAP)

## Identity
- Purpose: standalone per-tenant extension that replaces migrated posting group codes with new codes from a mapping stored in BC (mapping sets, field registry, Validate, Dry Run, Apply, Delete Old Codes, log). Origin: Jira ORANGEBCIMPL-418, brief `PG-REMAP.md`.
- App: Posting Group Remap, publisher Intelligent Systems. App folder `PGRemap`.
- Affix: PGR (suffix, from AppSourceCop.json).
- ID range: 58000-58099 (from app.json). Outside every ORANGE app range, so the app installs next to them.
- Version 29.0.0.0 (`app.json` and AL-Go `repoVersion` 29.0), same convention as the ORANGE repos.

## Target
- Baseline: application 29.0.0.0, runtime 17.0. Do not raise without the Tech Team Leader.
- Deployment: online (sandbox ORANGE_DEV).
- Depends on: Base Application only. No dependency on LS Central or on the ORANGE apps: fields of LS Central and other extensions are found at runtime (Field virtual table), never referenced in code.

## Layer rules
- One app holds schema and behaviour: `src/Tables`, `src/Enums`, `src/Codeunits`, `src/Pages`, `src/Permissions`.
- Keep the app independent: never add a dependency on LS Central or an ORANGE app; reach their tables and fields by name at runtime.
- Writes to customer data only through the engine (`PG Remap Engine PGR`): plain assignment and `Modify(false)`, never `Validate` (AC5).
- Additive schema only. Remove in two steps: `ObsoleteState = Pending` first, `Removed` in a later release.
- Every field has a `DataClassification` and a `Caption`.
- No SQL, no DotNet interop, no file system access (BC online).

## Branches and pull requests
- `main` is protected once the GitHub remote exists. Each change gets its own branch from `origin/main`, `<short-lowercase-description>-orangebcimpl-<n>` when it has a Jira ticket.
- Every commit message starts with `[ORANGEBCIMPL-<n>]` when it has a ticket.
- PR body ends with an **Object Labels** line: `PG_REMAP`, then each object touched as type letter + ID (T table, P page, C codeunit, E enum).
- The Tech Team Leader approves and merges. Agents never merge, approve or force-push.

## AL-Go
- AL-Go settings are in place (`.AL-Go/settings.json`, `.github/*.json`), but the workflows are parked in `.github/workflows-inactive` and do not run. Activation is a separate decision (see the README there).
- `DeployToORANGE_DEV.ContinuousDeployment` is false.

## Publishing (DEV)
- DEV is the sandbox `ORANGE_DEV`. Publishing is **manual** from VS Code with the `ORANGE_DEV` launch configuration.
- `schemaUpdateMode` is `Synchronize`. **Never ForceSync** in `ORANGE_DEV`: it holds migrated company data.
- `ORANGE_DEV` is shared by the whole dev team; say so in the team channel when you publish.
- Agents never publish and never bump versions.

## Scope and data rules
- Implement what the Jira story and the brief say. Differences from the brief are listed in `README.md` and in `.claude/specs`.
- No client names, prices or personal data in specs, comments, test data or documentation.
- Language: code, specs and PR texts in English. Jira comments are in Bulgarian.
