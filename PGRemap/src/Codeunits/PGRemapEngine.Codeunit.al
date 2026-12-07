codeunit 58002 "PG Remap Engine PGR"
{
    // Validate (R7, R8), Dry Run (R9), Apply (R10, R11) and Delete Old Codes (R13) of the posting group remap tool.
    // One record loop serves all three modes, so Dry Run counts exactly what Apply changes.
    // Plain assignment and Modify(false) only: no OnValidate side effects (AC5).

    Permissions =
        tabledata Customer = rm,
        tabledata Vendor = rm,
        tabledata Item = rm,
        tabledata "G/L Account" = rm,
        tabledata "Bank Account" = rm,
        tabledata "Fixed Asset" = rm,
        tabledata "FA Depreciation Book" = rm,
        tabledata "FA Subclass" = rm,
        tabledata Resource = rm,
        tabledata Employee = rm,
        tabledata Job = rm,
        tabledata Location = rm,
        tabledata "Item Charge" = rm,
        tabledata "Customer Price Group" = rm,
        tabledata "Customer Templ." = rm,
        tabledata "Vendor Templ." = rm,
        tabledata "Item Templ." = rm,
        tabledata "Employee Templ." = rm,
        tabledata "Config. Template Line" = rm,
        tabledata "Price List Line" = rm,
        tabledata "Sales & Receivables Setup" = rm,
        tabledata "Purchases & Payables Setup" = rm,
        tabledata "Gen. Journal Line" = rm,
        tabledata "Standard General Journal Line" = rm,
        tabledata "Item Journal Line" = rm,
        tabledata "Sales Header" = rm,
        tabledata "Sales Line" = rm,
        tabledata "Purchase Header" = rm,
        tabledata "Purchase Line" = rm,
        tabledata "VAT Rate Change Conversion" = rm,
        tabledata "Alt. Customer Posting Group" = rm,
        tabledata "Alt. Vendor Posting Group" = rm,
        tabledata "General Posting Setup" = rd,
        tabledata "VAT Posting Setup" = rd,
        tabledata "Inventory Posting Setup" = rd,
        tabledata "Customer Posting Group" = rd,
        tabledata "Vendor Posting Group" = rd,
        tabledata "Inventory Posting Group" = rd,
        tabledata "Gen. Business Posting Group" = rd,
        tabledata "Gen. Product Posting Group" = rd,
        tabledata "VAT Business Posting Group" = rd,
        tabledata "VAT Product Posting Group" = rd,
        tabledata "FA Posting Group" = rd,
        tabledata "Bank Account Posting Group" = rd,
        tabledata "Employee Posting Group" = rd,
        tabledata "Job Posting Group" = rd;

    trigger OnRun()
    begin
        // Isolated unit of work for Apply (one table) and Delete Old Codes (one code), see R10 / R13.
        PGRemapMgt.LoadSet(JobSetCode);
        PGRemapMgt.SetRun(JobRunNo, JobRunType, JobSetCode);
        case JobKind of
            JobKind::ApplyTable:
                begin
                    Mode := Mode::Apply;
                    LoadRegistry();
                    ProcessTable(JobTableNo);
                end;
            JobKind::DeleteOldCode:
                DeleteOldCode(JobGroupType, JobOldCode);
        end;
    end;

    var
        TempRegistry: Record "PG Remap Field PGR" temporary;
        PGRemapMgt: Codeunit "PG Remap Mgt. PGR";
        Mode: Option Validate,DryRun,Apply;
        JobKind: Option ApplyTable,DeleteOldCode;
        JobSetCode: Code[20];
        JobTableNo: Integer;
        JobRunNo: Integer;
        JobRunType: Enum "PG Remap Run Type PGR";
        JobGroupType: Enum "PG Remap Group Type PGR";
        JobOldCode: Code[20];
        LineRecords: Dictionary of [Text, Integer];
        LineErrors: Dictionary of [Text, Text];
        ProblemCounts: Dictionary of [Text, Integer];
        ChangeCounts: Dictionary of [Text, Integer];
        GroupIdCache: Dictionary of [Text, Guid];
        TableOrder: Dictionary of [Integer, Integer];
        NonLineErrorCount: Integer;
        WarningCount: Integer;
        ChangedRecords: Integer;
        ProgressDialog: Dialog;
        ProgressOpen: Boolean;
        ValidateAgainErr: Label 'Validate the set again. Apply is allowed only when the last validation has no errors and ran after the last change of the mapping or of the field registry.';
        ApplyQst: Label 'Apply set %1?\\Last dry run: %2 records in %3 places will change.\Posting group codes will be replaced in all enabled fields.', Comment = '%1 = set, %2 = records, %3 = places';
        ApplyNoDryRunQst: Label 'Apply set %1?\\No dry run since the last validation. Posting group codes will be replaced in all enabled fields.', Comment = '%1 = set';
        DeleteQst: Label 'Delete the old posting groups of set %1 that are no longer used, with their General / VAT / Inventory Posting Setup rows?', Comment = '%1 = set';
        NotAppliedErr: Label 'Apply set %1 before you delete the old codes.', Comment = '%1 = set';
        ProgressTxt: Label 'Posting group remap #1##########\Table #2##############################\@3@@@@@@@@@@@@@@@@@@@', Comment = '#1 = run type, #2 = table, @3 = progress';
        ValidateDoneMsg: Label 'Validation of set %1 finished: %2 errors, %3 warnings.', Comment = '%1 = set, %2 = errors, %3 = warnings';
        DryRunDoneMsg: Label 'Dry run of set %1 finished: %2 records would change. Errors: %3, warnings: %4. See the log for the details.', Comment = '%1 = set, %2 = records, %3 = errors, %4 = warnings';
        ApplyDoneMsg: Label 'Apply of set %1 finished with status %2: %3 records changed.', Comment = '%1 = set, %2 = status, %3 = records';
        DeleteDoneMsg: Label 'Delete Old Codes of set %1 finished. See the log for the details.', Comment = '%1 = set';
        UnmappedTxt: Label 'E1: old code used in %1 records has no mapping line.', Comment = '%1 = records';
        NoMatchTxt: Label 'E3: %1 records (context %2, old VAT Bus. %3) match no line of this old code.', Comment = '%1 = records, %2 = context, %3 = VAT bus code';
        AmbiguousTxt: Label 'E3: %1 records have no Customer / Vendor side but the old code has several context lines and no line with context All.', Comment = '%1 = records';
        NewEmptyTxt: Label 'E2: New Code is empty.';
        NewMissingTxt: Label 'E2: New Code %1 does not exist as a %2 group.', Comment = '%1 = code, %2 = group type';
        KeepMissingTxt: Label 'E2: the kept code does not exist as a %1 group.', Comment = '%1 = group type';
        ChainTxt: Label 'E6: New Code %1 is itself an old code mapped to %2. A second Apply would change it again.', Comment = '%1 = new code, %2 = next code';
        UnusedTxt: Label 'W4: the old code is not used in any enabled field.';
        DuplicateKeyTxt: Label 'E4: after Apply two records get the same primary key %1.', Comment = '%1 = key';
        GenSetupMissingTxt: Label 'W5: General Posting Setup %1 / %2 is missing.', Comment = '%1 = gen. bus., %2 = gen. prod.';
        VATSetupMissingTxt: Label 'W5: VAT Posting Setup %1 / %2 is missing.', Comment = '%1 = VAT bus., %2 = VAT prod.';
        InvSetupMissingTxt: Label 'W5: Inventory Posting Setup %1 / %2 is missing.', Comment = '%1 = location, %2 = inventory posting group';
        AccountMissingTxt: Label 'W1: account %1 in %2 does not exist.', Comment = '%1 = account, %2 = place';
        AccountNotPostingTxt: Label 'W1: account %1 in %2 is not a posting account.', Comment = '%1 = account, %2 = place';
        AccountBlockedTxt: Label 'W1: account %1 in %2 is blocked.', Comment = '%1 = account, %2 = place';
        NotMappedGroupTxt: Label 'W2: group %1 exists but no mapping line uses it.', Comment = '%1 = code';
        DefVATMissingTxt: Label 'W3: default VAT posting group %1 of group %2 does not exist.', Comment = '%1 = VAT group, %2 = group';
        ChangeTxt: Label '%1 records change.', Comment = '%1 = records';
        TableSkippedTxt: Label 'Table skipped by a subscriber of OnBeforeRemapTable.';
        StillUsedTxt: Label 'Not deleted: the code is still used in %1 records of %2.', Comment = '%1 = records, %2 = place';
        DeletedTxt: Label 'Deleted with %1 posting setup rows.', Comment = '%1 = rows';
        KeyTok: Label '%1|%2', Locked = true;
        E1KeyTok: Label 'E1|%1|%2|%3|%4', Locked = true;
        E3KeyTok: Label 'E3|%1|%2|%3|%4|%5|%6', Locked = true;
        E3AKeyTok: Label 'E3A|%1|%2|%3|%4', Locked = true;
        E4KeyTok: Label 'E4|%1|%2|%3||%4', Locked = true;
        ChangeKeyTok: Label '%1|%2|%3|%4|%5', Locked = true;
        ItemComboTok: Label '%1|%2|%3|%4', Locked = true;
        Key3Tok: Label '%1|%2|%3', Locked = true;
        PlaceTok: Label '%1.%2', Locked = true;

    #region Public entry points
    procedure ValidateSet(SetCode: Code[20])
    begin
        RunValidation(SetCode, false);
    end;

    procedure DryRunSet(SetCode: Code[20])
    begin
        RunValidation(SetCode, true);
    end;

    procedure ApplySet(SetCode: Code[20])
    var
        PGRemapSet: Record "PG Remap Set PGR";
        PGRemapSetup: Record "PG Remap Setup PGR";
        Worker: Codeunit "PG Remap Engine PGR";
        Events: Codeunit "PG Remap Events PGR";
        Skip: Boolean;
        HadErrors: Boolean;
        TableCount: Integer;
        Done: Integer;
        TableNo: Integer;
    begin
        PGRemapSet.Get(SetCode);
        PGRemapMgt.GetSetup(PGRemapSetup);
        CheckCanApply(PGRemapSet, PGRemapSetup);
        if GuiAllowed() then
            if not ConfirmApply(PGRemapSet) then
                exit;

        PGRemapMgt.LoadSet(SetCode);
        PGRemapMgt.StartRun(SetCode, Enum::"PG Remap Run Type PGR"::Apply);
        LoadRegistry();
        CollectTables(TableCount);
        OpenProgress(Format(Enum::"PG Remap Run Type PGR"::Apply));

        for Done := 1 to TableCount do begin
            TableNo := TableOrder.Get(Done);
            UpdateProgress(TableNo, Done, TableCount);
            Skip := false;
            Events.RaiseOnBeforeRemapTable(TableNo, Skip);
            if Skip then
                LogTable(TableNo, Enum::"PG Remap Result PGR"::Skipped, TableSkippedTxt)
            else
                if PGRemapSetup."Commit Per Table" then begin
                    Commit();
                    Clear(Worker);
                    Worker.SetApplyJob(SetCode, TableNo, PGRemapMgt.GetRunNo());
                    if Worker.Run() then
                        ChangedRecords += Worker.GetChangedRecords()
                    else begin
                        HadErrors := true;
                        LogTable(TableNo, Enum::"PG Remap Result PGR"::Error, GetLastErrorText());
                    end;
                end else begin
                    Mode := Mode::Apply;
                    ProcessTable(TableNo);
                end;
        end;
        CloseProgress();

        PGRemapSet.Get(SetCode);
        if HadErrors then
            PGRemapSet.Status := PGRemapSet.Status::"Applied with Errors"
        else
            PGRemapSet.Status := PGRemapSet.Status::Applied;
        PGRemapSet."Last Applied At" := CurrentDateTime();
        PGRemapSet."Last Applied By" := CopyStr(UserId(), 1, MaxStrLen(PGRemapSet."Last Applied By"));
        PGRemapSet."Last Run No." := PGRemapMgt.GetRunNo();
        PGRemapSet.Modify();
        if GuiAllowed() then
            Message(ApplyDoneMsg, SetCode, PGRemapSet.Status, ChangedRecords);
    end;

    procedure DeleteOldCodes(SetCode: Code[20])
    var
        PGRemapSet: Record "PG Remap Set PGR";
        PGRemapSetup: Record "PG Remap Setup PGR";
        TempLine: Record "PG Remap Line PGR" temporary;
        Worker: Codeunit "PG Remap Engine PGR";
        Done: Dictionary of [Text, Boolean];
        Pass: Integer;
        IsVATPass: Boolean;
    begin
        PGRemapSet.Get(SetCode);
        if PGRemapSet."Last Applied At" = 0DT then
            Error(NotAppliedErr, SetCode);
        if GuiAllowed() then
            if not Confirm(DeleteQst, false, SetCode) then
                exit;
        PGRemapMgt.GetSetup(PGRemapSetup);
        PGRemapMgt.LoadSet(SetCode);
        PGRemapMgt.StartRun(SetCode, Enum::"PG Remap Run Type PGR"::"Delete Old");
        PGRemapMgt.GetCachedLines(TempLine);

        // VAT groups last: the Def. VAT fields of the old general groups reference them.
        for Pass := 1 to 2 do begin
            TempLine.SetRange(Action, TempLine.Action::Map);
            if TempLine.FindSet() then
                repeat
                    IsVATPass := TempLine."Group Type" in [TempLine."Group Type"::"VAT Business", TempLine."Group Type"::"VAT Product"];
                    if (IsVATPass = (Pass = 2)) and (TempLine."New Code" <> '') and (TempLine."New Code" <> TempLine."Old Code") and
                       not Done.ContainsKey(PGRemapMgt.TypeKey(TempLine."Group Type", TempLine."Old Code"))
                    then begin
                        Done.Add(PGRemapMgt.TypeKey(TempLine."Group Type", TempLine."Old Code"), true);
                        if PGRemapMgt.GroupCodeExists(TempLine."Group Type", TempLine."Old Code") and
                           not PGRemapMgt.IsNewCode(TempLine."Group Type", TempLine."Old Code")
                        then begin
                            Commit();
                            Clear(Worker);
                            Worker.SetDeleteJob(SetCode, TempLine."Group Type", TempLine."Old Code", PGRemapMgt.GetRunNo());
                            if not Worker.Run() then
                                PGRemapMgt.LogEntry(PGRemapMgt.GetGroupTableNo(TempLine."Group Type"), 0, TempLine."Group Type", TempLine."Old Code", '', 0,
                                    Enum::"PG Remap Result PGR"::Error, GetLastErrorText());
                            PGRemapMgt.ClearGroupCodeCache();
                        end;
                    end;
                until TempLine.Next() = 0;
        end;
        PGRemapSet.Get(SetCode);
        PGRemapSet."Last Run No." := PGRemapMgt.GetRunNo();
        PGRemapSet.Modify();
        if GuiAllowed() then
            Message(DeleteDoneMsg, SetCode);
    end;

    procedure SetApplyJob(SetCode: Code[20]; TableNo: Integer; RunNo: Integer)
    begin
        JobKind := JobKind::ApplyTable;
        JobSetCode := SetCode;
        JobTableNo := TableNo;
        JobRunNo := RunNo;
        JobRunType := Enum::"PG Remap Run Type PGR"::Apply;
    end;

    procedure SetDeleteJob(SetCode: Code[20]; GroupType: Enum "PG Remap Group Type PGR"; OldCode: Code[20]; RunNo: Integer)
    begin
        JobKind := JobKind::DeleteOldCode;
        JobSetCode := SetCode;
        JobGroupType := GroupType;
        JobOldCode := OldCode;
        JobRunNo := RunNo;
        JobRunType := Enum::"PG Remap Run Type PGR"::"Delete Old";
    end;

    procedure GetChangedRecords(): Integer
    begin
        exit(ChangedRecords);
    end;
    #endregion

    #region Validate and Dry Run
    local procedure RunValidation(SetCode: Code[20]; IsDryRun: Boolean)
    var
        PGRemapSet: Record "PG Remap Set PGR";
        RunType: Enum "PG Remap Run Type PGR";
        TableCount: Integer;
        Done: Integer;
        ErrorLines: Integer;
    begin
        PGRemapSet.Get(SetCode);
        if IsDryRun then begin
            Mode := Mode::DryRun;
            RunType := RunType::"Dry Run";
        end else begin
            Mode := Mode::Validate;
            RunType := RunType::Validate;
        end;
        ClearStats();
        PGRemapMgt.LoadSet(SetCode);
        PGRemapMgt.StartRun(SetCode, RunType);
        LoadRegistry();
        CollectTables(TableCount);
        OpenProgress(Format(RunType));

        for Done := 1 to TableCount do begin
            UpdateProgress(TableOrder.Get(Done), Done, TableCount);
            ProcessTable(TableOrder.Get(Done));
        end;

        UpdateProgress(0, Done, TableCount);
        LogProblems();
        if IsDryRun then
            LogChanges();
        CheckPostingSetups();
        CheckAccounts();
        CheckGroupsNotMapped();
        ErrorLines := UpdateLines(SetCode);
        CloseProgress();

        PGRemapSet.Get(SetCode);
        PGRemapSet."Last Valid. Error Count" := ErrorLines + NonLineErrorCount;
        PGRemapSet."Last Valid. Warning Count" := WarningCount;
        if PGRemapSet."Last Valid. Error Count" = 0 then
            PGRemapSet.Status := PGRemapSet.Status::Validated
        else
            PGRemapSet.Status := PGRemapSet.Status::"Validated with Errors";
        PGRemapSet."Last Validated At" := CurrentDateTime();
        PGRemapSet."Last Validated By" := CopyStr(UserId(), 1, MaxStrLen(PGRemapSet."Last Validated By"));
        PGRemapSet."Last Run No." := PGRemapMgt.GetRunNo();
        if IsDryRun then
            PGRemapSet."Last Dry Run No." := PGRemapMgt.GetRunNo()
        else
            PGRemapSet."Last Dry Run No." := 0;
        PGRemapSet.Modify();

        if GuiAllowed() then
            if IsDryRun then
                Message(DryRunDoneMsg, SetCode, ChangedRecords, PGRemapSet."Last Valid. Error Count", WarningCount)
            else
                Message(ValidateDoneMsg, SetCode, PGRemapSet."Last Valid. Error Count", WarningCount);
    end;

    local procedure ClearStats()
    begin
        Clear(LineRecords);
        Clear(LineErrors);
        Clear(ProblemCounts);
        Clear(ChangeCounts);
        NonLineErrorCount := 0;
        WarningCount := 0;
        ChangedRecords := 0;
    end;

    local procedure LogProblems()
    var
        ProblemKey: Text;
        Parts: List of [Text];
        Records: Integer;
        TableNo: Integer;
        FieldNo: Integer;
        GroupOrdinal: Integer;
        GroupType: Enum "PG Remap Group Type PGR";
    begin
        // keys: Kind|Table|Field|GroupType|OldCode|Context|VATBus
        foreach ProblemKey in ProblemCounts.Keys() do begin
            Records := ProblemCounts.Get(ProblemKey);
            Parts := ProblemKey.Split('|');
            Evaluate(TableNo, Parts.Get(2));
            Evaluate(FieldNo, Parts.Get(3));
            Evaluate(GroupOrdinal, Parts.Get(4));
            GroupType := Enum::"PG Remap Group Type PGR".FromInteger(GroupOrdinal);
            case Parts.Get(1) of
                'E1':
                    begin
                        PGRemapMgt.LogEntry(TableNo, FieldNo, GroupType, CopyStr(Parts.Get(5), 1, 20), '', Records, Enum::"PG Remap Result PGR"::Error, StrSubstNo(UnmappedTxt, Records));
                        NonLineErrorCount += 1;
                    end;
                'E3':
                    PGRemapMgt.LogEntry(TableNo, FieldNo, GroupType, CopyStr(Parts.Get(5), 1, 20), '', Records, Enum::"PG Remap Result PGR"::Error,
                        StrSubstNo(NoMatchTxt, Records, Parts.Get(6), Parts.Get(7)));
                'E3A':
                    PGRemapMgt.LogEntry(TableNo, FieldNo, GroupType, CopyStr(Parts.Get(5), 1, 20), '', Records, Enum::"PG Remap Result PGR"::Error, StrSubstNo(AmbiguousTxt, Records));
                'E4':
                    begin
                        PGRemapMgt.LogEntry(TableNo, FieldNo, GroupType, CopyStr(Parts.Get(5), 1, 20), '', Records, Enum::"PG Remap Result PGR"::Error, StrSubstNo(DuplicateKeyTxt, Parts.Get(6)));
                        NonLineErrorCount += 1;
                    end;
            end;
        end;
    end;

    local procedure LogChanges()
    var
        ChangeKey: Text;
        Parts: List of [Text];
        TableNo: Integer;
        FieldNo: Integer;
        GroupOrdinal: Integer;
        Records: Integer;
    begin
        // keys: Table|Field|GroupType|Old|New
        foreach ChangeKey in ChangeCounts.Keys() do begin
            Records := ChangeCounts.Get(ChangeKey);
            Parts := ChangeKey.Split('|');
            Evaluate(TableNo, Parts.Get(1));
            Evaluate(FieldNo, Parts.Get(2));
            Evaluate(GroupOrdinal, Parts.Get(3));
            PGRemapMgt.LogEntry(TableNo, FieldNo, Enum::"PG Remap Group Type PGR".FromInteger(GroupOrdinal), CopyStr(Parts.Get(4), 1, 20), CopyStr(Parts.Get(5), 1, 20),
                Records, Enum::"PG Remap Result PGR"::OK, StrSubstNo(ChangeTxt, Records));
        end;
    end;

    local procedure UpdateLines(SetCode: Code[20]): Integer
    var
        PGRemapLine: Record "PG Remap Line PGR";
        MessageText: Text;
        Status: Enum "PG Remap Valid. Status PGR";
        LineKey: Text;
        Records: Integer;
        ErrorLines: Integer;
        NextCode: Code[20];
    begin
        PGRemapLine.SetRange("Set Code", SetCode);
        if PGRemapLine.FindSet() then
            repeat
                MessageText := '';
                Status := Status::OK;
                LineKey := PGRemapMgt.LineKey(PGRemapLine);
                Records := 0;
                if LineRecords.Get(LineKey, Records) then;

                case PGRemapLine.Action of
                    PGRemapLine.Action::Map:
                        if PGRemapLine."New Code" = '' then
                            AddLineMessage(MessageText, Status, Status::Error, NewEmptyTxt)
                        else begin
                            if not PGRemapMgt.GroupCodeExists(PGRemapLine."Group Type", PGRemapLine."New Code") then
                                AddLineMessage(MessageText, Status, Status::Error, StrSubstNo(NewMissingTxt, PGRemapLine."New Code", PGRemapLine."Group Type"));
                            if (PGRemapLine."New Code" <> PGRemapLine."Old Code") and PGRemapMgt.IsRetiredCode(PGRemapLine."Group Type", PGRemapLine."New Code") then begin
                                NextCode := GetNextCode(SetCode, PGRemapLine."Group Type", PGRemapLine."New Code");
                                AddLineMessage(MessageText, Status, Status::Error, StrSubstNo(ChainTxt, PGRemapLine."New Code", NextCode));
                            end;
                        end;
                    PGRemapLine.Action::Keep:
                        if not PGRemapMgt.GroupCodeExists(PGRemapLine."Group Type", PGRemapLine."Old Code") then
                            AddLineMessage(MessageText, Status, Status::Error, StrSubstNo(KeepMissingTxt, PGRemapLine."Group Type"));
                end;

                if LineErrors.ContainsKey(PGRemapMgt.TypeKey(PGRemapLine."Group Type", PGRemapLine."Old Code")) then
                    AddLineMessage(MessageText, Status, Status::Error, LineErrors.Get(PGRemapMgt.TypeKey(PGRemapLine."Group Type", PGRemapLine."Old Code")));

                if (Records = 0) and (PGRemapLine.Action <> PGRemapLine.Action::Skip) and (Status = Status::OK) then begin
                    AddLineMessage(MessageText, Status, Status::Warning, UnusedTxt);
                    WarningCount += 1;
                end;

                if Status = Status::Error then
                    ErrorLines += 1;
                PGRemapLine."Validation Status" := Status;
                PGRemapLine."Validation Message" := CopyStr(MessageText, 1, MaxStrLen(PGRemapLine."Validation Message"));
                PGRemapLine."Records in Data" := Records;
                PGRemapLine.Modify(false); // no OnModify: the tool's own results do not make the validation stale
            until PGRemapLine.Next() = 0;
        exit(ErrorLines);
    end;

    local procedure GetNextCode(SetCode: Code[20]; GroupType: Enum "PG Remap Group Type PGR"; OldCode: Code[20]): Code[20]
    var
        PGRemapLine: Record "PG Remap Line PGR";
    begin
        PGRemapLine.SetRange("Set Code", SetCode);
        PGRemapLine.SetRange("Group Type", GroupType);
        PGRemapLine.SetRange("Old Code", OldCode);
        PGRemapLine.SetRange(Action, PGRemapLine.Action::Map);
        PGRemapLine.SetFilter("New Code", '<>%1&<>%2', '', OldCode);
        if PGRemapLine.FindFirst() then
            exit(PGRemapLine."New Code");
        exit('');
    end;

    local procedure AddLineMessage(var MessageText: Text; var Status: Enum "PG Remap Valid. Status PGR"; NewStatus: Enum "PG Remap Valid. Status PGR"; NewMessage: Text)
    begin
        if MessageText <> '' then
            MessageText += ' ';
        MessageText += NewMessage;
        if NewStatus.AsInteger() > Status.AsInteger() then
            Status := NewStatus;
    end;
    #endregion

    #region Record loop (all modes)
    local procedure LoadRegistry()
    var
        PGRemapField: Record "PG Remap Field PGR";
    begin
        TempRegistry.Reset();
        TempRegistry.DeleteAll();
        if PGRemapField.FindSet() then
            repeat
                TempRegistry := PGRemapField;
                TempRegistry.Insert();
            until PGRemapField.Next() = 0;
    end;

    local procedure CollectTables(var TableCount: Integer)
    var
        Seen: Dictionary of [Integer, Boolean];
    begin
        // R10: tables in Process Order, then by table no.; TableOrder holds position -> table no.
        Clear(TableOrder);
        TableCount := 0;
        TempRegistry.Reset();
        TempRegistry.SetCurrentKey("Process Order", "Table No.");
        TempRegistry.SetRange(Enabled, true);
        if TempRegistry.FindSet() then
            repeat
                if not Seen.ContainsKey(TempRegistry."Table No.") then begin
                    Seen.Add(TempRegistry."Table No.", true);
                    TableCount += 1;
                    TableOrder.Add(TableCount, TempRegistry."Table No.");
                end;
            until TempRegistry.Next() = 0;
        TempRegistry.Reset();
    end;

    local procedure ProcessTable(TableNo: Integer)
    var
        TempTableFields: Record "PG Remap Field PGR" temporary;
        Events: Codeunit "PG Remap Events PGR";
        RecRef: RecordRef;
        FilterFields: Dictionary of [Integer, Boolean];
        NewValues: Dictionary of [Integer, Text];
        KeysSeen: Dictionary of [Text, Boolean];
        FieldNo: Integer;
        HasPKField: Boolean;
        IsDirty: Boolean;
        Changed: Integer;
    begin
        TempRegistry.Reset();
        TempRegistry.SetRange("Table No.", TableNo);
        TempRegistry.SetRange(Enabled, true);
        if not TempRegistry.FindSet() then
            exit;
        repeat
            TempTableFields := TempRegistry;
            TempTableFields.Insert();
            if TempRegistry."Is Primary Key" then
                HasPKField := true;
        until TempRegistry.Next() = 0;
        TempRegistry.Reset();

        RecRef.Open(TableNo);
        if TempTableFields.FindSet() then
            repeat
                RecRef.AddLoadFields(TempTableFields."Field No.");
                if TempTableFields."Condition Field No." <> 0 then
                    RecRef.AddLoadFields(TempTableFields."Condition Field No.");
                if TempTableFields."Side Field No." <> 0 then
                    RecRef.AddLoadFields(TempTableFields."Side Field No.");
                if TempTableFields."Context VAT Bus. Field No." <> 0 then
                    RecRef.AddLoadFields(TempTableFields."Context VAT Bus. Field No.");
                if not FilterFields.ContainsKey(TempTableFields."Field No.") then
                    FilterFields.Add(TempTableFields."Field No.", true);
            until TempTableFields.Next() = 0;
        AddItemIdLoadFields(RecRef);
        if TableNo = Database::"Config. Template Line" then begin
            RecRef.AddLoadFields(GetConfigTemplateTableIdFieldNo());
            RecRef.AddLoadFields(GetConfigTemplateFieldIdFieldNo());
        end;

        // only records where at least one registered field holds a value (cross-column OR)
        if not HasPKField then begin
            RecRef.FilterGroup(-1);
            foreach FieldNo in FilterFields.Keys() do
                RecRef.Field(FieldNo).SetFilter('<>%1', '');
            RecRef.FilterGroup(0);
        end;

        if Mode = Mode::Apply then
            RecRef.LockTable();
        if not RecRef.FindSet(Mode = Mode::Apply) then
            exit;
        repeat
            Clear(NewValues);
            EvaluateRecord(RecRef, TempTableFields, NewValues);
            if HasPKField and (Mode <> Mode::Apply) then
                CheckDuplicateKey(RecRef, TempTableFields, NewValues, KeysSeen);
            if Mode = Mode::Apply then begin
                IsDirty := WriteValues(RecRef, NewValues);
                if RefreshItemIds(RecRef) then
                    IsDirty := true;
                if IsDirty then begin
                    RecRef.Modify(false);
                    if NewValues.Count() > 0 then
                        RenameIfKeyChanged(RecRef, NewValues);
                    Events.RaiseOnAfterRemapRecord(RecRef);
                    Changed += 1;
                end;
            end else
                if NewValues.Count() > 0 then
                    Changed += 1;
        until RecRef.Next() = 0;
        ChangedRecords += Changed;

        if Mode = Mode::Apply then begin
            LogChanges();
            Clear(ChangeCounts);
        end;
    end;

    local procedure EvaluateRecord(var RecRef: RecordRef; var TempTableFields: Record "PG Remap Field PGR" temporary; var NewValues: Dictionary of [Integer, Text])
    var
        TempMatchedLine: Record "PG Remap Line PGR" temporary;
        FldRef: FieldRef;
        GroupType: Enum "PG Remap Group Type PGR";
        Context: Enum "PG Remap Context PGR";
        OldValue: Code[20];
        NewValue: Code[20];
        OldVATBus: Code[20];
        ValueText: Text;
        Outcome: Option Empty,Unmapped,NoMatch,Ambiguous,Skip,Keep,Map,Converted;
    begin
        // All values are read before anything is written: the Gen. Bus. context uses the OLD VAT Bus. code (R10).
        if TempTableFields.FindSet() then
            repeat
                if ConditionMatches(RecRef, TempTableFields) then begin
                    FldRef := RecRef.Field(TempTableFields."Field No.");
                    ValueText := Format(FldRef.Value());
                    GroupType := TempTableFields."Group Type";
                    Context := PGRemapMgt.GetRecordContext(TempTableFields, RecRef);
                    if TempTableFields.Condition = TempTableFields.Condition::"Text Value" then
                        if not GetTemplateLineGroup(RecRef, GroupType, Context) then
                            ValueText := '';
                    if (ValueText <> '') and (StrLen(ValueText) <= MaxStrLen(OldValue)) then begin
                        OldValue := CopyStr(ValueText, 1, MaxStrLen(OldValue));
                        OldVATBus := '';
                        if TempTableFields."Context VAT Bus. Field No." <> 0 then
                            OldVATBus := CopyStr(Format(RecRef.Field(TempTableFields."Context VAT Bus. Field No.").Value()), 1, MaxStrLen(OldVATBus));
                        PGRemapMgt.ResolveValue(GroupType, OldValue, Context, OldVATBus, NewValue, Outcome, TempMatchedLine);
                        CountOutcome(TempTableFields, GroupType, OldValue, NewValue, Context, OldVATBus, Outcome, TempMatchedLine);
                        if (Outcome = Outcome::Map) and (NewValue <> OldValue) then
                            NewValues.Set(TempTableFields."Field No.", NewValue);
                    end;
                end;
            until TempTableFields.Next() = 0;
    end;

    local procedure ConditionMatches(var RecRef: RecordRef; PGRemapField: Record "PG Remap Field PGR"): Boolean
    begin
        if PGRemapField.Condition in [PGRemapField.Condition::None, PGRemapField.Condition::"Text Value"] then
            exit(true);
        if PGRemapField."Condition Field No." = 0 then
            exit(false);
        exit(LowerCase(PGRemapMgt.GetOptionValueName(RecRef.Field(PGRemapField."Condition Field No."))) = LowerCase(PGRemapField."Condition Value"));
    end;

    local procedure CountOutcome(PGRemapField: Record "PG Remap Field PGR"; GroupType: Enum "PG Remap Group Type PGR"; OldValue: Code[20]; NewValue: Code[20]; Context: Enum "PG Remap Context PGR"; OldVATBus: Code[20]; Outcome: Option Empty,Unmapped,NoMatch,Ambiguous,Skip,Keep,Map,Converted; var TempMatchedLine: Record "PG Remap Line PGR" temporary)
    var
        ProblemKey: Text;
        LineKey: Text;
    begin
        case Outcome of
            Outcome::Unmapped:
                begin
                    ProblemKey := StrSubstNo(E1KeyTok, PGRemapField."Table No.", PGRemapField."Field No.", GroupType.AsInteger(), OldValue);
                    Increment(ProblemCounts, ProblemKey, 1);
                end;
            Outcome::NoMatch, Outcome::Ambiguous:
                begin
                    if Outcome = Outcome::NoMatch then
                        ProblemKey := StrSubstNo(E3KeyTok, PGRemapField."Table No.", PGRemapField."Field No.", GroupType.AsInteger(), OldValue, Context, OldVATBus)
                    else
                        ProblemKey := StrSubstNo(E3AKeyTok, PGRemapField."Table No.", PGRemapField."Field No.", GroupType.AsInteger(), OldValue);
                    Increment(ProblemCounts, ProblemKey, 1);
                    AddLineError(GroupType, OldValue, PGRemapField."Table No.", PGRemapField."Field No.", Context, OldVATBus, Outcome = Outcome::Ambiguous);
                end;
            Outcome::Skip, Outcome::Keep, Outcome::Map:
                begin
                    LineKey := PGRemapMgt.LineKey(TempMatchedLine);
                    Increment(LineRecords, LineKey, 1);
                    if (Outcome = Outcome::Map) and (NewValue <> OldValue) then
                        Increment(ChangeCounts, StrSubstNo(ChangeKeyTok, PGRemapField."Table No.", PGRemapField."Field No.", GroupType.AsInteger(), OldValue, NewValue), 1);
                end;
        end;
    end;

    local procedure AddLineError(GroupType: Enum "PG Remap Group Type PGR"; OldValue: Code[20]; TableNo: Integer; FieldNo: Integer; Context: Enum "PG Remap Context PGR"; OldVATBus: Code[20]; IsAmbiguous: Boolean)
    var
        LineErrorKey: Text;
        LineErrorTxt: Label 'E3: records in %1 (context %2, old VAT Bus. %3) match no line.', Comment = '%1 = table.field, %2 = context, %3 = VAT bus';
        LineAmbiguousTxt: Label 'E3: records in %1 have no side and the code has several context lines.', Comment = '%1 = table.field';
    begin
        LineErrorKey := PGRemapMgt.TypeKey(GroupType, OldValue);
        if LineErrors.ContainsKey(LineErrorKey) then
            exit;
        if IsAmbiguous then
            LineErrors.Add(LineErrorKey, StrSubstNo(LineAmbiguousTxt, StrSubstNo(PlaceTok, TableNo, FieldNo)))
        else
            LineErrors.Add(LineErrorKey, StrSubstNo(LineErrorTxt, StrSubstNo(PlaceTok, TableNo, FieldNo), Context, OldVATBus));
    end;

    local procedure Increment(var Counts: Dictionary of [Text, Integer]; CountKey: Text; Delta: Integer)
    var
        Value: Integer;
    begin
        if Counts.Get(CountKey, Value) then
            Counts.Set(CountKey, Value + Delta)
        else
            Counts.Add(CountKey, Delta);
    end;

    local procedure WriteValues(var RecRef: RecordRef; var NewValues: Dictionary of [Integer, Text]): Boolean
    var
        FieldNo: Integer;
    begin
        // plain assignment, never Validate (AC5); primary key fields are renamed after the Modify
        if NewValues.Count() = 0 then
            exit(false);
        foreach FieldNo in NewValues.Keys() do
            if not IsPrimaryKeyField(RecRef, FieldNo) then
                RecRef.Field(FieldNo).Value := NewValues.Get(FieldNo);
        exit(true);
    end;

    local procedure RenameIfKeyChanged(var RecRef: RecordRef; var NewValues: Dictionary of [Integer, Text])
    var
        FieldNo: Integer;
    begin
        foreach FieldNo in NewValues.Keys() do
            if IsPrimaryKeyField(RecRef, FieldNo) then begin
                RenameRecord(RecRef, NewValues);
                exit;
            end;
    end;

    local procedure RenameRecord(var RecRef: RecordRef; var NewValues: Dictionary of [Integer, Text])
    var
        KeyRef: KeyRef;
        Values: array[8] of Variant;
        Index: Integer;
        FieldNo: Integer;
        PKFieldCountErr: Label 'Table %1 has more than 8 primary key fields and cannot be renamed by the tool.', Comment = '%1 = table';
    begin
        KeyRef := RecRef.KeyIndex(1);
        if KeyRef.FieldCount() > 8 then
            Error(PKFieldCountErr, RecRef.Number());
        for Index := 1 to KeyRef.FieldCount() do begin
            FieldNo := KeyRef.FieldIndex(Index).Number();
            if NewValues.ContainsKey(FieldNo) then
                Values[Index] := NewValues.Get(FieldNo)
            else
                Values[Index] := KeyRef.FieldIndex(Index).Value();
        end;
        case KeyRef.FieldCount() of
            1:
                RecRef.Rename(Values[1]);
            2:
                RecRef.Rename(Values[1], Values[2]);
            3:
                RecRef.Rename(Values[1], Values[2], Values[3]);
            4:
                RecRef.Rename(Values[1], Values[2], Values[3], Values[4]);
            5:
                RecRef.Rename(Values[1], Values[2], Values[3], Values[4], Values[5]);
            6:
                RecRef.Rename(Values[1], Values[2], Values[3], Values[4], Values[5], Values[6]);
            7:
                RecRef.Rename(Values[1], Values[2], Values[3], Values[4], Values[5], Values[6], Values[7]);
            8:
                RecRef.Rename(Values[1], Values[2], Values[3], Values[4], Values[5], Values[6], Values[7], Values[8]);
        end;
    end;

    local procedure IsPrimaryKeyField(var RecRef: RecordRef; FieldNo: Integer): Boolean
    var
        KeyRef: KeyRef;
        Index: Integer;
    begin
        KeyRef := RecRef.KeyIndex(1);
        for Index := 1 to KeyRef.FieldCount() do
            if KeyRef.FieldIndex(Index).Number() = FieldNo then
                exit(true);
        exit(false);
    end;

    local procedure CheckDuplicateKey(var RecRef: RecordRef; var TempTableFields: Record "PG Remap Field PGR" temporary; var NewValues: Dictionary of [Integer, Text]; var KeysSeen: Dictionary of [Text, Boolean])
    var
        KeyRef: KeyRef;
        Index: Integer;
        FieldNo: Integer;
        KeyText: Text;
        NoGroupType: Enum "PG Remap Group Type PGR";
    begin
        // E4: the key every record has after Apply must stay unique
        KeyRef := RecRef.KeyIndex(1);
        for Index := 1 to KeyRef.FieldCount() do begin
            FieldNo := KeyRef.FieldIndex(Index).Number();
            if Index > 1 then
                KeyText += ',';
            if NewValues.ContainsKey(FieldNo) then
                KeyText += NewValues.Get(FieldNo)
            else
                KeyText += Format(KeyRef.FieldIndex(Index).Value());
        end;
        if KeysSeen.ContainsKey(KeyText) then
            Increment(ProblemCounts, StrSubstNo(E4KeyTok, RecRef.Number(), 0, NoGroupType.AsInteger(), KeyText.Replace('|', '/')), 1)
        else
            KeysSeen.Add(KeyText, true);
        if TempTableFields.IsEmpty() then; // fields are part of the key text through NewValues
    end;
    #endregion

    #region Special places: Item SystemId fields (R2/R10) and Config. Template Line (R2)
    local procedure AddItemIdLoadFields(var RecRef: RecordRef)
    var
        Item: Record Item;
    begin
        if RecRef.Number() <> Database::Item then
            exit;
        RecRef.AddLoadFields(Item.FieldNo("Inventory Posting Group"), Item.FieldNo("Inventory Posting Group Id"),
            Item.FieldNo("Gen. Prod. Posting Group"), Item.FieldNo("Gen. Prod. Posting Group Id"));
    end;

    local procedure RefreshItemIds(var RecRef: RecordRef): Boolean
    var
        Item: Record Item;
        Changed: Boolean;
    begin
        if RecRef.Number() <> Database::Item then
            exit(false);
        if RefreshIdField(RecRef, Item.FieldNo("Inventory Posting Group"), Item.FieldNo("Inventory Posting Group Id"), Enum::"PG Remap Group Type PGR"::Inventory) then
            Changed := true;
        if RefreshIdField(RecRef, Item.FieldNo("Gen. Prod. Posting Group"), Item.FieldNo("Gen. Prod. Posting Group Id"), Enum::"PG Remap Group Type PGR"::"Gen. Product") then
            Changed := true;
        exit(Changed);
    end;

    local procedure RefreshIdField(var RecRef: RecordRef; CodeFieldNo: Integer; IdFieldNo: Integer; GroupType: Enum "PG Remap Group Type PGR"): Boolean
    var
        GroupCode: Code[20];
        CurrentId: Guid;
        NewId: Guid;
        CacheKey: Text;
    begin
        GroupCode := CopyStr(Format(RecRef.Field(CodeFieldNo).Value()), 1, MaxStrLen(GroupCode));
        if GroupCode = '' then
            exit(false);
        CacheKey := PGRemapMgt.TypeKey(GroupType, GroupCode);
        if not GroupIdCache.Get(CacheKey, NewId) then begin
            if not PGRemapMgt.GetGroupSystemId(GroupType, GroupCode, NewId) then
                Clear(NewId);
            GroupIdCache.Add(CacheKey, NewId);
        end;
        if IsNullGuid(NewId) then
            exit(false);
        CurrentId := RecRef.Field(IdFieldNo).Value();
        if CurrentId = NewId then
            exit(false);
        RecRef.Field(IdFieldNo).Value := NewId;
        exit(true);
    end;

    local procedure GetTemplateLineGroup(var RecRef: RecordRef; var GroupType: Enum "PG Remap Group Type PGR"; var Context: Enum "PG Remap Context PGR"): Boolean
    var
        TargetTableNo: Integer;
        TargetFieldNo: Integer;
    begin
        // Default Value of a config. template line is converted only when its Field ID is a registered group field
        TargetTableNo := RecRef.Field(GetConfigTemplateTableIdFieldNo()).Value();
        TargetFieldNo := RecRef.Field(GetConfigTemplateFieldIdFieldNo()).Value();
        TempRegistry.Reset();
        TempRegistry.SetRange("Table No.", TargetTableNo);
        TempRegistry.SetRange("Field No.", TargetFieldNo);
        TempRegistry.SetRange(Condition, TempRegistry.Condition::None);
        if not TempRegistry.FindFirst() then begin
            TempRegistry.Reset();
            exit(false);
        end;
        GroupType := TempRegistry."Group Type";
        case TempRegistry.Side of
            TempRegistry.Side::Customer:
                Context := Context::Customer;
            TempRegistry.Side::Vendor:
                Context := Context::Vendor;
            TempRegistry.Side::"G/L Account":
                Context := Context::"G/L Account";
            else
                Context := Context::All;
        end;
        TempRegistry.Reset();
        exit(true);
    end;

    local procedure GetConfigTemplateTableIdFieldNo(): Integer
    var
        ConfigTemplateLine: Record "Config. Template Line";
    begin
        exit(ConfigTemplateLine.FieldNo("Table ID"));
    end;

    local procedure GetConfigTemplateFieldIdFieldNo(): Integer
    var
        ConfigTemplateLine: Record "Config. Template Line";
    begin
        exit(ConfigTemplateLine.FieldNo("Field ID"));
    end;
    #endregion

    #region W5: posting setup combinations (warning, does not block Apply; was E5 until 2026-12-07)
    local procedure CheckPostingSetups()
    var
        GenBusCodes: Dictionary of [Code[20], Boolean];
        GenProdCodes: Dictionary of [Code[20], Boolean];
        VATBusCodes: Dictionary of [Code[20], Boolean];
        VATProdCodes: Dictionary of [Code[20], Boolean];
        InvPGCodes: Dictionary of [Code[20], Boolean];
        LocationCodes: Dictionary of [Code[20], Boolean];
        GenPairs: Dictionary of [Text, Boolean];
        VATPairs: Dictionary of [Text, Boolean];
        InvPairs: Dictionary of [Text, Boolean];
    begin
        CollectPartyCodes(GenBusCodes, VATBusCodes);
        CollectProductCodes(GenProdCodes, VATProdCodes, InvPGCodes);
        CollectLocationCodes(LocationCodes);

        AddCartesian(GenPairs, GenBusCodes, GenProdCodes);
        AddCartesian(VATPairs, VATBusCodes, VATProdCodes);
        AddCartesian(InvPairs, LocationCodes, InvPGCodes);
        AddConvertedSetupPairs(GenPairs, VATPairs, InvPairs);

        CheckPairs(GenPairs, 1);
        CheckPairs(VATPairs, 2);
        CheckPairs(InvPairs, 3);
    end;

    local procedure CollectPartyCodes(var GenBusCodes: Dictionary of [Code[20], Boolean]; var VATBusCodes: Dictionary of [Code[20], Boolean])
    var
        Customer: Record Customer;
        Vendor: Record Vendor;
        Context: Enum "PG Remap Context PGR";
    begin
        Customer.SetLoadFields("Gen. Bus. Posting Group", "VAT Bus. Posting Group");
        if Customer.FindSet() then
            repeat
                AddFinal(GenBusCodes, Enum::"PG Remap Group Type PGR"::"Gen. Business", Customer."Gen. Bus. Posting Group", Context::Customer, Customer."VAT Bus. Posting Group");
                AddFinal(VATBusCodes, Enum::"PG Remap Group Type PGR"::"VAT Business", Customer."VAT Bus. Posting Group", Context::Customer, '');
            until Customer.Next() = 0;
        Vendor.SetLoadFields("Gen. Bus. Posting Group", "VAT Bus. Posting Group");
        if Vendor.FindSet() then
            repeat
                AddFinal(GenBusCodes, Enum::"PG Remap Group Type PGR"::"Gen. Business", Vendor."Gen. Bus. Posting Group", Context::Vendor, Vendor."VAT Bus. Posting Group");
                AddFinal(VATBusCodes, Enum::"PG Remap Group Type PGR"::"VAT Business", Vendor."VAT Bus. Posting Group", Context::Vendor, '');
            until Vendor.Next() = 0;
    end;

    local procedure CollectProductCodes(var GenProdCodes: Dictionary of [Code[20], Boolean]; var VATProdCodes: Dictionary of [Code[20], Boolean]; var InvPGCodes: Dictionary of [Code[20], Boolean])
    var
        Item: Record Item;
        GLAccount: Record "G/L Account";
        Resource: Record Resource;
        ItemCharge: Record "Item Charge";
        Context: Enum "PG Remap Context PGR";
        Seen: Dictionary of [Text, Boolean];
        ComboKey: Text;
    begin
        // distinct combinations first: Item has many rows and few distinct values
        Item.SetLoadFields(Type, "Gen. Prod. Posting Group", "VAT Prod. Posting Group", "Inventory Posting Group");
        if Item.FindSet() then
            repeat
                ComboKey := StrSubstNo(ItemComboTok, Item.Type.AsInteger(), Item."Gen. Prod. Posting Group", Item."VAT Prod. Posting Group", Item."Inventory Posting Group");
                if not Seen.ContainsKey(ComboKey) then begin
                    Seen.Add(ComboKey, true);
                    AddFinal(GenProdCodes, Enum::"PG Remap Group Type PGR"::"Gen. Product", Item."Gen. Prod. Posting Group", Context::All, '');
                    AddFinal(VATProdCodes, Enum::"PG Remap Group Type PGR"::"VAT Product", Item."VAT Prod. Posting Group", Context::All, '');
                    if Item.Type = Item.Type::Inventory then
                        AddFinal(InvPGCodes, Enum::"PG Remap Group Type PGR"::Inventory, Item."Inventory Posting Group", Context::All, '');
                end;
            until Item.Next() = 0;
        GLAccount.SetLoadFields("Gen. Prod. Posting Group", "VAT Prod. Posting Group");
        if GLAccount.FindSet() then
            repeat
                AddFinal(GenProdCodes, Enum::"PG Remap Group Type PGR"::"Gen. Product", GLAccount."Gen. Prod. Posting Group", Context::"G/L Account", '');
                AddFinal(VATProdCodes, Enum::"PG Remap Group Type PGR"::"VAT Product", GLAccount."VAT Prod. Posting Group", Context::"G/L Account", '');
            until GLAccount.Next() = 0;
        Resource.SetLoadFields("Gen. Prod. Posting Group", "VAT Prod. Posting Group");
        if Resource.FindSet() then
            repeat
                AddFinal(GenProdCodes, Enum::"PG Remap Group Type PGR"::"Gen. Product", Resource."Gen. Prod. Posting Group", Context::All, '');
                AddFinal(VATProdCodes, Enum::"PG Remap Group Type PGR"::"VAT Product", Resource."VAT Prod. Posting Group", Context::All, '');
            until Resource.Next() = 0;
        ItemCharge.SetLoadFields("Gen. Prod. Posting Group", "VAT Prod. Posting Group");
        if ItemCharge.FindSet() then
            repeat
                AddFinal(GenProdCodes, Enum::"PG Remap Group Type PGR"::"Gen. Product", ItemCharge."Gen. Prod. Posting Group", Context::All, '');
                AddFinal(VATProdCodes, Enum::"PG Remap Group Type PGR"::"VAT Product", ItemCharge."VAT Prod. Posting Group", Context::All, '');
            until ItemCharge.Next() = 0;
    end;

    local procedure CollectLocationCodes(var LocationCodes: Dictionary of [Code[20], Boolean])
    var
        Location: Record Location;
    begin
        LocationCodes.Set('', true);
        Location.SetLoadFields(Code);
        if Location.FindSet() then
            repeat
                LocationCodes.Set(Location.Code, true);
            until Location.Next() = 0;
    end;

    local procedure AddFinal(var Codes: Dictionary of [Code[20], Boolean]; GroupType: Enum "PG Remap Group Type PGR"; OldValue: Code[20]; Context: Enum "PG Remap Context PGR"; OldVATBus: Code[20])
    var
        TempMatchedLine: Record "PG Remap Line PGR" temporary;
        NewValue: Code[20];
        Outcome: Option Empty,Unmapped,NoMatch,Ambiguous,Skip,Keep,Map,Converted;
    begin
        if OldValue = '' then
            exit;
        // unresolved values are reported as E1 / E3 by the record loop; here only resolvable values count
        if not PGRemapMgt.ResolveValue(GroupType, OldValue, Context, OldVATBus, NewValue, Outcome, TempMatchedLine) then
            exit;
        if NewValue <> '' then
            Codes.Set(NewValue, true);
    end;

    local procedure AddCartesian(var Pairs: Dictionary of [Text, Boolean]; var FirstCodes: Dictionary of [Code[20], Boolean]; var SecondCodes: Dictionary of [Code[20], Boolean])
    var
        FirstCode: Code[20];
        SecondCode: Code[20];
    begin
        foreach FirstCode in FirstCodes.Keys() do
            foreach SecondCode in SecondCodes.Keys() do
                Pairs.Set(StrSubstNo(KeyTok, FirstCode, SecondCode), true);
    end;

    local procedure AddConvertedSetupPairs(var GenPairs: Dictionary of [Text, Boolean]; var VATPairs: Dictionary of [Text, Boolean]; var InvPairs: Dictionary of [Text, Boolean])
    var
        GeneralPostingSetup: Record "General Posting Setup";
        VATPostingSetup: Record "VAT Posting Setup";
        InventoryPostingSetup: Record "Inventory Posting Setup";
        NoLocationType: Enum "PG Remap Group Type PGR";
    begin
        // old setup rows that contain a retired code must exist again with the new codes
        GeneralPostingSetup.SetLoadFields("Gen. Bus. Posting Group", "Gen. Prod. Posting Group");
        if GeneralPostingSetup.FindSet() then
            repeat
                AddConvertedPair(GenPairs, Enum::"PG Remap Group Type PGR"::"Gen. Business", GeneralPostingSetup."Gen. Bus. Posting Group", true,
                    Enum::"PG Remap Group Type PGR"::"Gen. Product", GeneralPostingSetup."Gen. Prod. Posting Group");
            until GeneralPostingSetup.Next() = 0;
        VATPostingSetup.SetLoadFields("VAT Bus. Posting Group", "VAT Prod. Posting Group");
        if VATPostingSetup.FindSet() then
            repeat
                AddConvertedPair(VATPairs, Enum::"PG Remap Group Type PGR"::"VAT Business", VATPostingSetup."VAT Bus. Posting Group", true,
                    Enum::"PG Remap Group Type PGR"::"VAT Product", VATPostingSetup."VAT Prod. Posting Group");
            until VATPostingSetup.Next() = 0;
        InventoryPostingSetup.SetLoadFields("Location Code", "Invt. Posting Group Code");
        if InventoryPostingSetup.FindSet() then
            repeat
                AddConvertedPair(InvPairs, NoLocationType, InventoryPostingSetup."Location Code", false,
                    Enum::"PG Remap Group Type PGR"::Inventory, InventoryPostingSetup."Invt. Posting Group Code");
            until InventoryPostingSetup.Next() = 0;
    end;

    local procedure AddConvertedPair(var Pairs: Dictionary of [Text, Boolean]; FirstType: Enum "PG Remap Group Type PGR"; FirstCode: Code[20]; FirstIsGroup: Boolean; SecondType: Enum "PG Remap Group Type PGR"; SecondCode: Code[20])
    var
        FirstCandidates: List of [Code[20]];
        SecondCandidates: List of [Code[20]];
        FirstNew: Code[20];
        SecondNew: Code[20];
        FirstRetired: Boolean;
        SecondRetired: Boolean;
    begin
        if FirstIsGroup then
            FirstRetired := PGRemapMgt.IsRetiredCode(FirstType, FirstCode);
        SecondRetired := PGRemapMgt.IsRetiredCode(SecondType, SecondCode);
        if not (FirstRetired or SecondRetired) then
            exit;
        if FirstIsGroup then
            GetCandidates(FirstType, FirstCode, FirstCandidates)
        else
            FirstCandidates.Add(FirstCode);
        GetCandidates(SecondType, SecondCode, SecondCandidates);
        foreach FirstNew in FirstCandidates do
            foreach SecondNew in SecondCandidates do
                Pairs.Set(StrSubstNo(KeyTok, FirstNew, SecondNew), true);
    end;

    local procedure GetCandidates(GroupType: Enum "PG Remap Group Type PGR"; OldCode: Code[20]; var Candidates: List of [Code[20]])
    var
        TempLine: Record "PG Remap Line PGR" temporary;
    begin
        // the codes an old code can become, over all its context lines
        if not PGRemapMgt.IsOldCode(GroupType, OldCode) then begin
            Candidates.Add(OldCode);
            exit;
        end;
        PGRemapMgt.GetCachedLines(TempLine);
        TempLine.SetRange("Group Type", GroupType);
        TempLine.SetRange("Old Code", OldCode);
        if TempLine.FindSet() then
            repeat
                if (TempLine.Action = TempLine.Action::Map) and (TempLine."New Code" <> '') then begin
                    if not Candidates.Contains(TempLine."New Code") then
                        Candidates.Add(TempLine."New Code");
                end else
                    if not Candidates.Contains(OldCode) then
                        Candidates.Add(OldCode);
            until TempLine.Next() = 0;
    end;

    local procedure CheckPairs(var Pairs: Dictionary of [Text, Boolean]; SetupKind: Integer)
    var
        GeneralPostingSetup: Record "General Posting Setup";
        VATPostingSetup: Record "VAT Posting Setup";
        InventoryPostingSetup: Record "Inventory Posting Setup";
        PairKey: Text;
        Parts: List of [Text];
        FirstCode: Code[20];
        SecondCode: Code[20];
        Exists: Boolean;
    begin
        foreach PairKey in Pairs.Keys() do begin
            Parts := PairKey.Split('|');
            FirstCode := CopyStr(Parts.Get(1), 1, MaxStrLen(FirstCode));
            SecondCode := CopyStr(Parts.Get(2), 1, MaxStrLen(SecondCode));
            case SetupKind of
                1:
                    begin
                        Exists := GeneralPostingSetup.Get(FirstCode, SecondCode);
                        if not Exists then
                            LogSetupWarning(Database::"General Posting Setup", Enum::"PG Remap Group Type PGR"::"Gen. Business", FirstCode, SecondCode, StrSubstNo(GenSetupMissingTxt, FirstCode, SecondCode));
                    end;
                2:
                    begin
                        Exists := VATPostingSetup.Get(FirstCode, SecondCode);
                        if not Exists then
                            LogSetupWarning(Database::"VAT Posting Setup", Enum::"PG Remap Group Type PGR"::"VAT Business", FirstCode, SecondCode, StrSubstNo(VATSetupMissingTxt, FirstCode, SecondCode));
                    end;
                3:
                    begin
                        Exists := InventoryPostingSetup.Get(FirstCode, SecondCode);
                        if not Exists then
                            LogSetupWarning(Database::"Inventory Posting Setup", Enum::"PG Remap Group Type PGR"::Inventory, FirstCode, SecondCode, StrSubstNo(InvSetupMissingTxt, FirstCode, SecondCode));
                    end;
            end;
        end;
    end;

    local procedure LogSetupWarning(TableNo: Integer; GroupType: Enum "PG Remap Group Type PGR"; FirstCode: Code[20]; SecondCode: Code[20]; MessageText: Text)
    begin
        // ORANGEBCIMPL-418 (Mila, 2026-12-04): many combinations are never posted, so a missing one must not block Apply
        PGRemapMgt.LogEntry(TableNo, 0, GroupType, FirstCode, SecondCode, 0, Enum::"PG Remap Result PGR"::Warning, MessageText);
        WarningCount += 1;
    end;
    #endregion

    #region W1-W3: accounts and groups
    local procedure CheckAccounts()
    var
        GeneralPostingSetup: Record "General Posting Setup";
        VATPostingSetup: Record "VAT Posting Setup";
        InventoryPostingSetup: Record "Inventory Posting Setup";
        GenBusPostingGroup: Record "Gen. Business Posting Group";
        GenProdPostingGroup: Record "Gen. Product Posting Group";
        RecRef: RecordRef;
        Checked: Dictionary of [Text, Boolean];
        Ordinal: Integer;
        GroupType: Enum "PG Remap Group Type PGR";
    begin
        // W1 on the setups that stay after Apply (no retired code in their key)
        if GeneralPostingSetup.FindSet() then
            repeat
                if not (PGRemapMgt.IsRetiredCode(GroupType::"Gen. Business", GeneralPostingSetup."Gen. Bus. Posting Group") or
                        PGRemapMgt.IsRetiredCode(GroupType::"Gen. Product", GeneralPostingSetup."Gen. Prod. Posting Group"))
                then begin
                    RecRef.GetTable(GeneralPostingSetup);
                    CheckAccountFields(RecRef, Checked);
                end;
            until GeneralPostingSetup.Next() = 0;
        if VATPostingSetup.FindSet() then
            repeat
                if not (PGRemapMgt.IsRetiredCode(GroupType::"VAT Business", VATPostingSetup."VAT Bus. Posting Group") or
                        PGRemapMgt.IsRetiredCode(GroupType::"VAT Product", VATPostingSetup."VAT Prod. Posting Group"))
                then begin
                    RecRef.GetTable(VATPostingSetup);
                    CheckAccountFields(RecRef, Checked);
                end;
            until VATPostingSetup.Next() = 0;
        if InventoryPostingSetup.FindSet() then
            repeat
                if not PGRemapMgt.IsRetiredCode(GroupType::Inventory, InventoryPostingSetup."Invt. Posting Group Code") then begin
                    RecRef.GetTable(InventoryPostingSetup);
                    CheckAccountFields(RecRef, Checked);
                end;
            until InventoryPostingSetup.Next() = 0;

        // account fields of the group tables themselves (customer, vendor, FA, bank ... posting groups)
        foreach Ordinal in Enum::"PG Remap Group Type PGR".Ordinals() do begin
            GroupType := Enum::"PG Remap Group Type PGR".FromInteger(Ordinal);
            Clear(RecRef);
            RecRef.Open(PGRemapMgt.GetGroupTableNo(GroupType));
            if RecRef.FindSet() then
                repeat
                    if not PGRemapMgt.IsRetiredCode(GroupType, CopyStr(Format(RecRef.Field(PGRemapMgt.GetGroupCodeFieldNo(GroupType)).Value()), 1, 20)) then
                        CheckAccountFields(RecRef, Checked);
                until RecRef.Next() = 0;
            RecRef.Close();
        end;

        // W3: default VAT groups of the general groups that stay
        if GenBusPostingGroup.FindSet() then
            repeat
                if not PGRemapMgt.IsRetiredCode(GroupType::"Gen. Business", GenBusPostingGroup.Code) then
                    if (GenBusPostingGroup."Def. VAT Bus. Posting Group" <> '') and
                       not PGRemapMgt.GroupCodeExists(GroupType::"VAT Business", GenBusPostingGroup."Def. VAT Bus. Posting Group")
                    then
                        LogWarning(Database::"Gen. Business Posting Group", GroupType::"Gen. Business", GenBusPostingGroup.Code,
                            StrSubstNo(DefVATMissingTxt, GenBusPostingGroup."Def. VAT Bus. Posting Group", GenBusPostingGroup.Code));
            until GenBusPostingGroup.Next() = 0;
        if GenProdPostingGroup.FindSet() then
            repeat
                if not PGRemapMgt.IsRetiredCode(GroupType::"Gen. Product", GenProdPostingGroup.Code) then
                    if (GenProdPostingGroup."Def. VAT Prod. Posting Group" <> '') and
                       not PGRemapMgt.GroupCodeExists(GroupType::"VAT Product", GenProdPostingGroup."Def. VAT Prod. Posting Group")
                    then
                        LogWarning(Database::"Gen. Product Posting Group", GroupType::"Gen. Product", GenProdPostingGroup.Code,
                            StrSubstNo(DefVATMissingTxt, GenProdPostingGroup."Def. VAT Prod. Posting Group", GenProdPostingGroup.Code));
            until GenProdPostingGroup.Next() = 0;
    end;

    local procedure CheckAccountFields(var RecRef: RecordRef; var Checked: Dictionary of [Text, Boolean])
    var
        "Field": Record "Field";
        GLAccount: Record "G/L Account";
        AccountNo: Code[20];
        Place: Text;
        NoGroupType: Enum "PG Remap Group Type PGR";
    begin
        Field.SetRange(TableNo, RecRef.Number());
        Field.SetRange(RelationTableNo, Database::"G/L Account");
        Field.SetRange(Class, Field.Class::Normal);
        Field.SetFilter(ObsoleteState, '<>%1', Field.ObsoleteState::Removed);
        if Field.FindSet() then
            repeat
                AccountNo := CopyStr(Format(RecRef.Field(Field."No.").Value()), 1, MaxStrLen(AccountNo));
                Place := StrSubstNo(PlaceTok, RecRef.Caption(), Field."Field Caption");
                if (AccountNo <> '') and not Checked.ContainsKey(StrSubstNo(Key3Tok, RecRef.Number(), Field."No.", AccountNo)) then begin
                    Checked.Add(StrSubstNo(Key3Tok, RecRef.Number(), Field."No.", AccountNo), true);
                    GLAccount.SetLoadFields("Account Type", Blocked);
                    if not GLAccount.Get(AccountNo) then
                        LogWarningField(RecRef.Number(), Field."No.", NoGroupType, AccountNo, StrSubstNo(AccountMissingTxt, AccountNo, Place))
                    else
                        if GLAccount."Account Type" <> GLAccount."Account Type"::Posting then
                            LogWarningField(RecRef.Number(), Field."No.", NoGroupType, AccountNo, StrSubstNo(AccountNotPostingTxt, AccountNo, Place))
                        else
                            if GLAccount.Blocked then
                                LogWarningField(RecRef.Number(), Field."No.", NoGroupType, AccountNo, StrSubstNo(AccountBlockedTxt, AccountNo, Place));
                end;
            until Field.Next() = 0;
    end;

    local procedure CheckGroupsNotMapped()
    var
        RecRef: RecordRef;
        Ordinal: Integer;
        GroupType: Enum "PG Remap Group Type PGR";
        GroupCode: Code[20];
    begin
        // W2: a group in the group table that no mapping line uses (neither as old nor as new code)
        foreach Ordinal in Enum::"PG Remap Group Type PGR".Ordinals() do begin
            GroupType := Enum::"PG Remap Group Type PGR".FromInteger(Ordinal);
            Clear(RecRef);
            RecRef.Open(PGRemapMgt.GetGroupTableNo(GroupType));
            if RecRef.FindSet() then
                repeat
                    GroupCode := CopyStr(Format(RecRef.Field(PGRemapMgt.GetGroupCodeFieldNo(GroupType)).Value()), 1, MaxStrLen(GroupCode));
                    if not (PGRemapMgt.IsOldCode(GroupType, GroupCode) or PGRemapMgt.IsNewCode(GroupType, GroupCode)) then
                        LogWarning(RecRef.Number(), GroupType, GroupCode, StrSubstNo(NotMappedGroupTxt, GroupCode));
                until RecRef.Next() = 0;
            RecRef.Close();
        end;
    end;

    local procedure LogWarning(TableNo: Integer; GroupType: Enum "PG Remap Group Type PGR"; GroupCode: Code[20]; MessageText: Text)
    begin
        LogWarningField(TableNo, 0, GroupType, GroupCode, MessageText);
    end;

    local procedure LogWarningField(TableNo: Integer; FieldNo: Integer; GroupType: Enum "PG Remap Group Type PGR"; GroupCode: Code[20]; MessageText: Text)
    begin
        PGRemapMgt.LogEntry(TableNo, FieldNo, GroupType, GroupCode, '', 0, Enum::"PG Remap Result PGR"::Warning, MessageText);
        WarningCount += 1;
    end;
    #endregion

    #region Delete Old Codes (R13)
    local procedure DeleteOldCode(GroupType: Enum "PG Remap Group Type PGR"; OldCode: Code[20])
    var
        PGRemapField: Record "PG Remap Field PGR";
        RecRef: RecordRef;
        GroupTableNo: Integer;
        UsedRecords: Integer;
        SetupRows: Integer;
    begin
        GroupTableNo := PGRemapMgt.GetGroupTableNo(GroupType);

        // usage in every registered field of this group type, enabled or not (conservative: the condition is ignored)
        PGRemapField.SetRange("Group Type", GroupType);
        if PGRemapField.FindSet() then
            repeat
                if not ((PGRemapField."Table No." = GroupTableNo) and (PGRemapField."Field No." = PGRemapMgt.GetGroupCodeFieldNo(GroupType))) and
                   not PGRemapMgt.IsPostingMatrixTable(PGRemapField."Table No.") and
                   (PGRemapField.Condition <> PGRemapField.Condition::"Text Value")
                then begin
                    Clear(RecRef);
                    RecRef.Open(PGRemapField."Table No.");
                    RecRef.Field(PGRemapField."Field No.").SetRange(OldCode);
                    UsedRecords := RecRef.Count();
                    RecRef.Close();
                    if UsedRecords > 0 then begin
                        PGRemapMgt.LogEntry(PGRemapField."Table No.", PGRemapField."Field No.", GroupType, OldCode, '', UsedRecords,
                            Enum::"PG Remap Result PGR"::Skipped, StrSubstNo(StillUsedTxt, UsedRecords, StrSubstNo(PlaceTok, PGRemapField."Table No.", PGRemapField."Field No.")));
                        exit;
                    end;
                end;
            until PGRemapField.Next() = 0;

        SetupRows := DeleteSetupRows(GroupType, OldCode);

        Clear(RecRef);
        RecRef.Open(GroupTableNo);
        RecRef.Field(PGRemapMgt.GetGroupCodeFieldNo(GroupType)).SetRange(OldCode);
        if RecRef.FindFirst() then
            RecRef.Delete(true);
        PGRemapMgt.LogEntry(GroupTableNo, 0, GroupType, OldCode, '', 1, Enum::"PG Remap Result PGR"::OK, StrSubstNo(DeletedTxt, SetupRows));
    end;

    local procedure DeleteSetupRows(GroupType: Enum "PG Remap Group Type PGR"; OldCode: Code[20]): Integer
    var
        GeneralPostingSetup: Record "General Posting Setup";
        VATPostingSetup: Record "VAT Posting Setup";
        InventoryPostingSetup: Record "Inventory Posting Setup";
        Rows: Integer;
    begin
        case GroupType of
            GroupType::"Gen. Business":
                begin
                    GeneralPostingSetup.SetRange("Gen. Bus. Posting Group", OldCode);
                    Rows := GeneralPostingSetup.Count();
                    GeneralPostingSetup.DeleteAll(true);
                end;
            GroupType::"Gen. Product":
                begin
                    GeneralPostingSetup.SetRange("Gen. Prod. Posting Group", OldCode);
                    Rows := GeneralPostingSetup.Count();
                    GeneralPostingSetup.DeleteAll(true);
                end;
            GroupType::"VAT Business":
                begin
                    VATPostingSetup.SetRange("VAT Bus. Posting Group", OldCode);
                    Rows := VATPostingSetup.Count();
                    VATPostingSetup.DeleteAll(true);
                end;
            GroupType::"VAT Product":
                begin
                    VATPostingSetup.SetRange("VAT Prod. Posting Group", OldCode);
                    Rows := VATPostingSetup.Count();
                    VATPostingSetup.DeleteAll(true);
                end;
            GroupType::Inventory:
                begin
                    InventoryPostingSetup.SetRange("Invt. Posting Group Code", OldCode);
                    Rows := InventoryPostingSetup.Count();
                    InventoryPostingSetup.DeleteAll(true);
                end;
        end;
        exit(Rows);
    end;
    #endregion

    #region Apply checks, progress and log helpers
    local procedure CheckCanApply(PGRemapSet: Record "PG Remap Set PGR"; PGRemapSetup: Record "PG Remap Setup PGR")
    begin
        // R10 / AC3
        if (PGRemapSet."Last Validated At" = 0DT) or (PGRemapSet."Last Valid. Error Count" <> 0) then
            Error(ValidateAgainErr);
        if PGRemapSet."Last Validated At" < PGRemapSet."Last Modified At" then
            Error(ValidateAgainErr);
        if PGRemapSet."Last Validated At" < PGRemapSetup."Registry Changed At" then
            Error(ValidateAgainErr);
    end;

    local procedure ConfirmApply(PGRemapSet: Record "PG Remap Set PGR"): Boolean
    var
        PGRemapLog: Record "PG Remap Log PGR";
        Records: Integer;
        Places: Integer;
    begin
        if PGRemapSet."Last Dry Run No." = 0 then
            exit(Confirm(ApplyNoDryRunQst, false, PGRemapSet.Code));
        PGRemapLog.SetCurrentKey("Set Code", "Run No.", Result);
        PGRemapLog.SetRange("Set Code", PGRemapSet.Code);
        PGRemapLog.SetRange("Run No.", PGRemapSet."Last Dry Run No.");
        PGRemapLog.SetRange(Result, PGRemapLog.Result::OK);
        PGRemapLog.SetFilter("Field No.", '<>0');
        PGRemapLog.CalcSums(Records);
        Records := PGRemapLog.Records;
        Places := PGRemapLog.Count();
        exit(Confirm(ApplyQst, false, PGRemapSet.Code, Records, Places));
    end;

    local procedure LogTable(TableNo: Integer; Result: Enum "PG Remap Result PGR"; MessageText: Text)
    var
        NoGroupType: Enum "PG Remap Group Type PGR";
    begin
        PGRemapMgt.LogEntry(TableNo, 0, NoGroupType, '', '', 0, Result, MessageText);
    end;

    local procedure OpenProgress(RunTypeText: Text)
    begin
        if not GuiAllowed() then
            exit;
        ProgressDialog.Open(ProgressTxt);
        ProgressDialog.Update(1, RunTypeText);
        ProgressOpen := true;
    end;

    local procedure UpdateProgress(TableNo: Integer; Done: Integer; Total: Integer)
    var
        AllObjWithCaption: Record AllObjWithCaption;
    begin
        if not ProgressOpen then
            exit;
        if TableNo <> 0 then
            if AllObjWithCaption.Get(AllObjWithCaption."Object Type"::Table, TableNo) then
                ProgressDialog.Update(2, AllObjWithCaption."Object Caption");
        if Total > 0 then
            ProgressDialog.Update(3, Round(Done / Total * 10000, 1));
    end;

    local procedure CloseProgress()
    begin
        if ProgressOpen then
            ProgressDialog.Close();
        ProgressOpen := false;
    end;
    #endregion

}
