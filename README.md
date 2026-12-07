# Posting Group Remap

Business Central per-tenant extension that replaces migrated posting group codes with new codes, from a mapping stored in BC. The mapping is entered once and applied again after every data migration run.

Origin: Jira ORANGEBCIMPL-418 (brief `PG-REMAP.md`, rules R1-R15, acceptance criteria AC1-AC6).

| | |
|---|---|
| App | Posting Group Remap, publisher Intelligent Systems, version 29.0.0.0 (app folder `PGRemap`) |
| Target | BC online, application / platform 29.0, runtime 17.0 |
| Dependencies | none (Base Application only). LS Central and extension fields are found at runtime. |
| ID range | 58000-58099 |
| Affix | PGR (suffix) |
| Permission set | `PG Remap PGR` |

## Objects

| Type | IDs | Objects |
|---|---|---|
| Table | 58000-58004 | PG Remap Set, Line, Field (registry), Log, Setup |
| Enum | 58000-58010 | Set Status, Group Type, Context, Action, Valid. Status, Field Category, Condition, Side, Field Source, Run Type, Result (all extensible) |
| Codeunit | 58000 | PG Remap Mgt. PGR: group tables, mapping cache, value resolution (R6), log |
| Codeunit | 58001 | PG Remap Registry PGR: Load Fields (R1-R3) |
| Codeunit | 58002 | PG Remap Engine PGR: Validate, Dry Run, Apply, Delete Old Codes (R7-R13); also its own isolated worker |
| Codeunit | 58003 | PG Remap Mapping PGR: Load Old Codes (R4), Excel import / export (R5) |
| Codeunit | 58004 | PG Remap Job PGR: job queue entry (Parameter String = set code) |
| Codeunit | 58005 | PG Remap Events PGR: OnBeforeRemapTable, OnAfterRemapRecord |
| Page | 58000-58005 | Sets, Set, Lines, Fields, Log Entries, Setup |
| Permission set | 58000 | PG Remap PGR |

## How to use

1. Load the new groups and the new General / VAT / Inventory Posting Setup with a Config. Package. The tool does not create them.
2. **Posting Group Remap Fields** > **Load Fields**. Review Enabled per field (posted documents, ledger entries, buffers, group definitions and posting matrices are off by default).
3. **Posting Group Remap Sets** > new set (e.g. ORANGE-01) > **Import from Excel**. The export format and the Gap-Fit sheet "Мапинг" are both accepted ("Клиенти, VAT Bus = X" becomes Context Customer + Context VAT Bus. Code X).
4. **Load Old Codes** (after the import, so the new codes are known): adds a line for every code in a group table or in the data that the set does not cover yet.
5. **Validate** until there are no errors, then **Dry Run** to see the counts, then **Apply** (or a job queue entry with codeunit 58004).
6. Optional: **Delete Old Codes**.
7. After the next migration run: Validate, Dry Run, Apply again. The mapping and the log are not touched by the migration.

## Design decisions and differences from the brief

- Registry key is Table No., Field No., **Condition Value**: one field can hold several group types by condition (Sales Line."Posting Group": Type Item = Inventory, Type Fixed Asset = FA). Conditional default rows replace the scan row of the same field.
- Side enum has an extra value `G/L Account`. `From Account Type` reads the side per record from Account Type, Source Type or Price Type (Customer / Sale = Customer, Vendor / Purchase = Vendor).
- Default side by table name: vendor / purchase tables = Vendor; customer, sales, service, price tables, Item (price VAT Bus.), LSC Store and LSC Retail Setup = Customer; G/L Account = G/L Account; journals and Price List Line per record.
- LS infocode default: LSC Information Subcode."Trigger Code" when "Trigger Function" = 'VAT Bus. Post. Grp'.
- Apply writes per record through RecordRef: plain assignment and `Modify(false)`, no OnValidate (AC5). All old values of a record are read before anything is written, so the Gen. Bus. context uses the old VAT Bus. code (R10). Primary key fields are renamed.
- Item "Inventory Posting Group Id" / "Gen. Prod. Posting Group Id" are refreshed from the SystemId of the current group in the same Modify.
- Apply is refused when the last validation has errors or is older than the last change of the lines (set) or of the field registry (setup) (R10, AC3).
- Extra error **E6**: a New Code that is itself the old code of another Map line (chain A->B->C); without it a second Apply would change the data again (AC6).
- A Map line whose New Code equals the Old Code is stored as Keep, so Delete Old Codes never treats it as an old code.
- E1 counts only codes used in the data; a group-table code that no line uses is warning W2.
- W5 (was E5) follows the brief: Customer / Vendor Gen. Bus. x Item / G/L Account / Resource / Item Charge Gen. Prod. (same for VAT), Location (incl. blank) x Inventory Posting Group of inventory items, plus the old setup rows converted through the mapping.
- W5 is a warning since 2026-12-07 (Mila, ORANGEBCIMPL-418): many combinations are never posted, so a missing General / VAT / Inventory Posting Setup row is logged but does not block Apply. A combination that is really used fails at posting time, so review the W5 lines in the log before Apply.
- Commit Per Table (setup, default on): each table runs isolated; an error in one table ends the run as Applied with Errors and the other tables continue.

## Not done yet

- Automated tests (R6 resolution, R7 checks, R10 ordering).
- The engine's Permissions property lists the standard tables; tables found later by the scan (LS Central, other extensions) need the user's own rights.

## Repository layout

Same layout as the ORANGE repositories:

| Path | |
|---|---|
| `PGRemap/` | the app (`app.json`, `src/`, `.vscode/launch.json` with the `ORANGE_DEV` configuration) |
| `.AL-Go/settings.json` | AL-Go project settings (app folder `PGRemap`, affix PGR, ORANGE_DEV without continuous deployment) |
| `.github/` | AL-Go repo settings; workflows parked in `.github/workflows-inactive` (not run by GitHub) |
| `.claude/` | agent settings and change records (`specs/`) |
| `PG_REMAP.code-workspace` | VS Code workspace |

## Build and publish

Open `PG_REMAP.code-workspace` in VS Code. Symbols: download them with the `ORANGE_DEV` launch configuration, or copy the Microsoft packages into `PGRemap/.alpackages`. Publish with `ORANGE_DEV` (Synchronize). Never ForceSync a sandbox that holds migrated data.
