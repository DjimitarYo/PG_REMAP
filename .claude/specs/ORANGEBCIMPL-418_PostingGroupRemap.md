ticket: ORANGEBCIMPL-418
type: feature
date: 2026-11-26
app: Posting Group Remap
branch: main (initial version)
title: Posting group remap tool (mapping stored in BC)
objects: table 58000-58004; enum 58000-58010; codeunit 58000-58005; page 58000-58005; permissionset 58000 "PG Remap PGR"
events: OnBeforeRemapTable(TableNo, var Skip), OnAfterRemapRecord(var RecRef) in codeunit 58005 "PG Remap Events PGR"
keywords: posting group; remap; migration; mapping set; validate; dry run; apply
rules: R1-R15 of the brief PG-REMAP.md (Jira attachment); AC1-AC6

# Change record: Posting group remap tool

Implements the Jira story and the brief `PG-REMAP.md` (attached to ORANGEBCIMPL-418) as a standalone app (first built as a Core + Solution change in the ORANGE repos, then moved here; nothing was merged there).

## Placement
- One app, no dependency on LS Central or the ORANGE apps. ID range 58000-58099, affix PGR.
- Five logic codeunits: shared helpers (Mgt.), field registry, mapping/Excel, engine (Validate / Dry Run / Apply / Delete Old) and the job queue entry, plus the events codeunit. The engine is also its own worker (`Codeunit.Run` per table / per deleted code) so an error in one table is isolated (R10).

## Decisions and differences from the brief
- `PG Remap Field PGR` key is Table No., Field No., **Condition Value** (brief: Table No., Field No.). One field can hold several group types by condition (Sales Line."Posting Group": Type Item = Inventory, Type Fixed Asset = FA).
- Side enum has an extra value `G/L Account`. `From Account Type` reads the side per record from Account Type, Source Type or Price Type (Customer/Sale = Customer, Vendor/Purchase = Vendor).
- Default side (R3) by table name: vendor/purchase tables = Vendor; customer/sales/service/price tables, Item (price VAT Bus.), LSC Store and LSC Retail Setup = Customer; G/L Account = G/L Account; journals and Price List Line per record.
- Conditional default rows replace the scan row of the same field (fields with a conditional TableRelation are found by the scan with their first relation only).
- LS infocode default: LSC Information Subcode."Trigger Code" when "Trigger Function" = 'VAT Bus. Post. Grp' (VAT Business).
- Apply writes per record through RecordRef with plain assignment and `Modify(false)` (AC5). RecordRef has no ModifyAll; one Modify per record also keeps the "read old values first" rule (R10). Primary key fields are renamed (`RecordRef.Rename`).
- Item "Inventory Posting Group Id" / "Gen. Prod. Posting Group Id" are refreshed from the SystemId of the current group in the same Modify.
- Extra fields: set `Last Modified At`, `Last Valid. Error Count`, `Last Valid. Warning Count`, `Last Dry Run No.`, `Line Count`; setup `Registry Changed At`. Apply is refused when the last validation has errors, or is older than the last change of the lines (set) or the registry (setup) (R10, AC3).
- Added error **E6**: a New Code that is itself the old code of another Map line (chain A->B->C). Without it a second Apply would change the data again (AC6).
- A Map line whose New Code equals the Old Code is stored as Keep (import and page), so Delete Old Codes never treats it as an old code.
- E1 counts only codes used in the data. A group-table code that no line uses is warning W2 (the new groups from the Config. Package are in the same tables).
- W5 (was E5) follows the brief: Customer/Vendor Gen. Bus. x Item/G/L Account/Resource/Item Charge Gen. Prod. (same for VAT), Location (incl. blank) x Inventory Posting Group of inventory items, plus the old setup rows converted through the mapping (all candidate new codes of a context-split old code).
- W5 is a warning since 2026-12-07 (Mila, ORANGEBCIMPL-418): many combinations are never posted, so a missing General / VAT / Inventory Posting Setup row is logged but does not block Apply. A combination that is really used fails at posting time, so review the W5 lines in the log before Apply.
- Excel import accepts the export columns and the Gap-Fit sheet "Мапинг" (Bulgarian headers; "Клиенти, VAT Bus = X" is split into Context Customer + Context VAT Bus. Code X; missing Action = Map).
- Load Old Codes skips codes that are already a New Code of the set: import the mapping first, then Load Old Codes.
- One permission set `PG Remap PGR` (table data, codeunits, pages).

## Not done
- Automated tests (R6, R7, R10 ordering): no test app yet (AL-Go `doNotBuildTests`).
- The Permissions property of the engine lists the standard Base App tables; LS Central and other tables found by the scan need the user's own rights (brief §6).
