codeunit 58000 "PG Remap Mgt. PGR"
{
    // Shared helpers of the posting group remap tool :
    // group tables, mapping cache, value resolution (R6), field value helpers and the log.

    var
        TempLineCache: Record "PG Remap Line PGR" temporary;
        OldCodeIndex: Dictionary of [Text, Boolean];
        NewCodeIndex: Dictionary of [Text, Boolean];
        RetiredCodeIndex: Dictionary of [Text, Code[20]];
        GroupCodeCache: Dictionary of [Text, Boolean];
        LoadedSetCode: Code[20];
        CurrRunNo: Integer;
        CurrRunType: Enum "PG Remap Run Type PGR";
        CurrSetCode: Code[20];
        RunStartedAt: DateTime;
        LineKeyTok: Label '%1|%2|%3|%4', Locked = true;
        TypeKeyTok: Label '%1|%2', Locked = true;

    #region Group tables
    procedure GetGroupTableNo(GroupType: Enum "PG Remap Group Type PGR"): Integer
    begin
        case GroupType of
            GroupType::Customer:
                exit(Database::"Customer Posting Group");
            GroupType::Vendor:
                exit(Database::"Vendor Posting Group");
            GroupType::Inventory:
                exit(Database::"Inventory Posting Group");
            GroupType::"Gen. Business":
                exit(Database::"Gen. Business Posting Group");
            GroupType::"Gen. Product":
                exit(Database::"Gen. Product Posting Group");
            GroupType::"VAT Business":
                exit(Database::"VAT Business Posting Group");
            GroupType::"VAT Product":
                exit(Database::"VAT Product Posting Group");
            GroupType::FA:
                exit(Database::"FA Posting Group");
            GroupType::"Bank Account":
                exit(Database::"Bank Account Posting Group");
            GroupType::Employee:
                exit(Database::"Employee Posting Group");
            GroupType::Job:
                exit(Database::"Job Posting Group");
        end;
        exit(0);
    end;

    procedure TryGetGroupType(GroupTableNo: Integer; var GroupType: Enum "PG Remap Group Type PGR"): Boolean
    var
        Ordinal: Integer;
    begin
        foreach Ordinal in Enum::"PG Remap Group Type PGR".Ordinals() do begin
            GroupType := Enum::"PG Remap Group Type PGR".FromInteger(Ordinal);
            if GetGroupTableNo(GroupType) = GroupTableNo then
                exit(true);
        end;
        exit(false);
    end;

    procedure IsGroupTable(TableNo: Integer): Boolean
    var
        GroupType: Enum "PG Remap Group Type PGR";
    begin
        exit(TryGetGroupType(TableNo, GroupType));
    end;

    procedure IsPostingMatrixTable(TableNo: Integer): Boolean
    begin
        exit(TableNo in [Database::"General Posting Setup", Database::"VAT Posting Setup", Database::"Inventory Posting Setup"]);
    end;

    procedure GetGroupCodeFieldNo(GroupType: Enum "PG Remap Group Type PGR"): Integer
    var
        RecRef: RecordRef;
        KeyRef: KeyRef;
    begin
        RecRef.Open(GetGroupTableNo(GroupType));
        KeyRef := RecRef.KeyIndex(1);
        exit(KeyRef.FieldIndex(1).Number);
    end;

    procedure GroupCodeExists(GroupType: Enum "PG Remap Group Type PGR"; GroupCode: Code[20]): Boolean
    var
        RecRef: RecordRef;
        FldRef: FieldRef;
        Exists: Boolean;
        CacheKey: Text;
    begin
        if GroupCode = '' then
            exit(false);
        CacheKey := TypeKey(GroupType, GroupCode);
        if GroupCodeCache.Get(CacheKey, Exists) then
            exit(Exists);
        RecRef.Open(GetGroupTableNo(GroupType));
        FldRef := RecRef.Field(GetGroupCodeFieldNo(GroupType));
        FldRef.SetRange(GroupCode);
        Exists := not RecRef.IsEmpty();
        GroupCodeCache.Set(CacheKey, Exists);
        exit(Exists);
    end;

    procedure GetGroupSystemId(GroupType: Enum "PG Remap Group Type PGR"; GroupCode: Code[20]; var Id: Guid): Boolean
    var
        RecRef: RecordRef;
        FldRef: FieldRef;
    begin
        Clear(Id);
        if GroupCode = '' then
            exit(false);
        RecRef.Open(GetGroupTableNo(GroupType));
        FldRef := RecRef.Field(GetGroupCodeFieldNo(GroupType));
        FldRef.SetRange(GroupCode);
        if not RecRef.FindFirst() then
            exit(false);
        Id := RecRef.Field(RecRef.SystemIdNo()).Value();
        exit(true);
    end;

    procedure ClearGroupCodeCache()
    begin
        Clear(GroupCodeCache);
    end;
    #endregion

    #region Mapping cache and resolution (R6, R11)
    procedure LoadSet(SetCode: Code[20])
    var
        PGRemapLine: Record "PG Remap Line PGR";
        OldCodeKey: Text;
    begin
        TempLineCache.Reset();
        TempLineCache.DeleteAll();
        Clear(OldCodeIndex);
        Clear(NewCodeIndex);
        Clear(RetiredCodeIndex);
        ClearGroupCodeCache();
        LoadedSetCode := SetCode;

        PGRemapLine.SetRange("Set Code", SetCode);
        if PGRemapLine.FindSet() then
            repeat
                TempLineCache := PGRemapLine;
                TempLineCache.Insert();
                OldCodeKey := TypeKey(PGRemapLine."Group Type", PGRemapLine."Old Code");
                OldCodeIndex.Set(OldCodeKey, true);
                case PGRemapLine.Action of
                    PGRemapLine.Action::Map:
                        if PGRemapLine."New Code" <> '' then begin
                            NewCodeIndex.Set(TypeKey(PGRemapLine."Group Type", PGRemapLine."New Code"), true);
                            if PGRemapLine."New Code" <> PGRemapLine."Old Code" then
                                RetiredCodeIndex.Set(OldCodeKey, PGRemapLine."New Code");
                        end;
                    PGRemapLine.Action::Keep:
                        NewCodeIndex.Set(OldCodeKey, true);
                end;
            until PGRemapLine.Next() = 0;
    end;

    procedure GetLoadedSetCode(): Code[20]
    begin
        exit(LoadedSetCode);
    end;

    procedure GetCachedLines(var TempLine: Record "PG Remap Line PGR" temporary)
    begin
        TempLine.Reset();
        TempLine.DeleteAll();
        TempLineCache.Reset();
        if TempLineCache.FindSet() then
            repeat
                TempLine := TempLineCache;
                TempLine.Insert();
            until TempLineCache.Next() = 0;
    end;

    procedure IsOldCode(GroupType: Enum "PG Remap Group Type PGR"; GroupCode: Code[20]): Boolean
    begin
        exit(OldCodeIndex.ContainsKey(TypeKey(GroupType, GroupCode)));
    end;

    procedure IsNewCode(GroupType: Enum "PG Remap Group Type PGR"; GroupCode: Code[20]): Boolean
    begin
        exit(NewCodeIndex.ContainsKey(TypeKey(GroupType, GroupCode)));
    end;

    /// <summary>True when a Map line moves this code to another code (the code goes away after Apply).</summary>
    procedure IsRetiredCode(GroupType: Enum "PG Remap Group Type PGR"; GroupCode: Code[20]): Boolean
    begin
        exit(RetiredCodeIndex.ContainsKey(TypeKey(GroupType, GroupCode)));
    end;

    /// <summary>
    /// Resolves one field value (R6). Outcome: Empty (no value), Unmapped (old code without line, E1),
    /// NoMatch / Ambiguous (no or several context lines, E3), Skip, Keep, Map, Converted (already a new code, R11).
    /// NewValue is the value the field must hold after Apply.
    /// </summary>
    procedure ResolveValue(GroupType: Enum "PG Remap Group Type PGR"; OldValue: Code[20]; RecordContext: Enum "PG Remap Context PGR"; OldVATBusCode: Code[20]; var NewValue: Code[20]; var Outcome: Option Empty,Unmapped,NoMatch,Ambiguous,Skip,Keep,Map,Converted; var MatchedLine: Record "PG Remap Line PGR" temporary): Boolean
    var
        Found: Boolean;
    begin
        NewValue := OldValue;
        Clear(MatchedLine);
        if OldValue = '' then begin
            Outcome := Outcome::Empty;
            exit(true);
        end;

        if not IsOldCode(GroupType, OldValue) then begin
            if IsNewCode(GroupType, OldValue) then
                Outcome := Outcome::Converted
            else
                Outcome := Outcome::Unmapped;
            exit(Outcome = Outcome::Converted);
        end;

        if RecordContext <> RecordContext::All then begin
            if OldVATBusCode <> '' then
                Found := FindCachedLine(GroupType, OldValue, RecordContext, OldVATBusCode);
            if not Found then
                Found := FindCachedLine(GroupType, OldValue, RecordContext, '');
        end;
        if (not Found) and (OldVATBusCode <> '') then
            Found := FindCachedLine(GroupType, OldValue, RecordContext::All, OldVATBusCode);
        if not Found then
            Found := FindCachedLine(GroupType, OldValue, RecordContext::All, '');

        if not Found then begin
            TempLineCache.Reset();
            TempLineCache.SetRange("Group Type", GroupType);
            TempLineCache.SetRange("Old Code", OldValue);
            if (RecordContext = RecordContext::All) and (TempLineCache.Count() > 1) then
                Outcome := Outcome::Ambiguous
            else
                Outcome := Outcome::NoMatch;
            TempLineCache.Reset();
            exit(false);
        end;

        MatchedLine := TempLineCache;
        TempLineCache.Reset();
        case MatchedLine.Action of
            MatchedLine.Action::Skip:
                Outcome := Outcome::Skip;
            MatchedLine.Action::Keep:
                Outcome := Outcome::Keep;
            MatchedLine.Action::Map:
                if (MatchedLine."New Code" = '') or (MatchedLine."New Code" = OldValue) then
                    Outcome := Outcome::Keep
                else begin
                    Outcome := Outcome::Map;
                    NewValue := MatchedLine."New Code";
                end;
        end;
        if (MatchedLine.Action = MatchedLine.Action::Map) and (MatchedLine."New Code" = '') then
            exit(false); // E2: reported on the line by Validate
        exit(true);
    end;

    local procedure FindCachedLine(GroupType: Enum "PG Remap Group Type PGR"; OldCode: Code[20]; Context: Enum "PG Remap Context PGR"; VATBusCode: Code[20]): Boolean
    begin
        TempLineCache.Reset();
        exit(TempLineCache.Get(LoadedSetCode, GroupType, OldCode, Context, VATBusCode));
    end;

    procedure LineKey(PGRemapLine: Record "PG Remap Line PGR"): Text
    begin
        exit(StrSubstNo(LineKeyTok, PGRemapLine."Group Type".AsInteger(), PGRemapLine."Old Code", PGRemapLine.Context.AsInteger(), PGRemapLine."Context VAT Bus. Code"));
    end;

    procedure TypeKey(GroupType: Enum "PG Remap Group Type PGR"; GroupCode: Code[20]): Text
    begin
        exit(StrSubstNo(TypeKeyTok, GroupType.AsInteger(), GroupCode));
    end;
    #endregion

    #region Record context (R3)
    procedure GetRecordContext(PGRemapField: Record "PG Remap Field PGR"; var RecRef: RecordRef): Enum "PG Remap Context PGR"
    var
        Context: Enum "PG Remap Context PGR";
    begin
        case PGRemapField.Side of
            PGRemapField.Side::Customer:
                exit(Context::Customer);
            PGRemapField.Side::Vendor:
                exit(Context::Vendor);
            PGRemapField.Side::"G/L Account":
                exit(Context::"G/L Account");
            PGRemapField.Side::"From Account Type":
                if PGRemapField."Side Field No." <> 0 then
                    exit(ContextFromValueName(GetOptionValueName(RecRef.Field(PGRemapField."Side Field No."))));
        end;
        exit(Context::All);
    end;

    procedure ContextFromValueName(ValueName: Text): Enum "PG Remap Context PGR"
    var
        Context: Enum "PG Remap Context PGR";
    begin
        case LowerCase(ValueName) of
            'customer', 'sale':
                exit(Context::Customer);
            'vendor', 'purchase':
                exit(Context::Vendor);
            'g/l account':
                exit(Context::"G/L Account");
        end;
        exit(Context::All);
    end;
    #endregion

    #region Field value helpers
    /// <summary>Language-independent name of the current value of an Option or Enum field.</summary>
    procedure GetOptionValueName(FldRef: FieldRef): Text
    var
        Ordinal: Integer;
        Index: Integer;
    begin
        if not (FldRef.Type in [FieldType::Option]) then
            exit(Format(FldRef.Value()));
        // format 2 gives the ordinal of an Option / Enum value, independent of the user's language
        if not Evaluate(Ordinal, Format(FldRef.Value(), 0, 2)) then
            exit(Format(FldRef.Value(), 0, 9));
        if FldRef.EnumValueCount() > 0 then begin
            for Index := 1 to FldRef.EnumValueCount() do
                if FldRef.GetEnumValueOrdinal(Index) = Ordinal then
                    exit(FldRef.GetEnumValueName(Index));
            exit('');
        end;
        exit(SelectStr(Ordinal + 1, FldRef.OptionMembers()));
    end;

    procedure FindTableNo(TableName: Text): Integer
    var
        AllObj: Record AllObj;
    begin
        AllObj.SetRange("Object Type", AllObj."Object Type"::Table);
        AllObj.SetRange("Object Name", CopyStr(TableName, 1, MaxStrLen(AllObj."Object Name")));
        if AllObj.FindFirst() then
            exit(AllObj."Object ID");
        exit(0);
    end;

    procedure FindFieldNo(TableNo: Integer; FieldName: Text): Integer
    var
        "Field": Record "Field";
    begin
        if TableNo = 0 then
            exit(0);
        Field.SetRange(TableNo, TableNo);
        Field.SetRange(FieldName, CopyStr(FieldName, 1, MaxStrLen(Field.FieldName)));
        Field.SetFilter(ObsoleteState, '<>%1', Field.ObsoleteState::Removed);
        if Field.FindFirst() then
            exit(Field."No.");
        exit(0);
    end;
    #endregion

    #region Log
    procedure StartRun(SetCode: Code[20]; RunType: Enum "PG Remap Run Type PGR"): Integer
    var
        PGRemapLog: Record "PG Remap Log PGR";
    begin
        PGRemapLog.SetCurrentKey("Run No.");
        if PGRemapLog.FindLast() then
            CurrRunNo := PGRemapLog."Run No." + 1
        else
            CurrRunNo := 1;
        CurrRunType := RunType;
        CurrSetCode := SetCode;
        RunStartedAt := CurrentDateTime();
        exit(CurrRunNo);
    end;

    procedure SetRun(RunNo: Integer; RunType: Enum "PG Remap Run Type PGR"; SetCode: Code[20])
    begin
        CurrRunNo := RunNo;
        CurrRunType := RunType;
        CurrSetCode := SetCode;
        RunStartedAt := CurrentDateTime();
    end;

    procedure GetRunNo(): Integer
    begin
        exit(CurrRunNo);
    end;

    procedure LogEntry(TableNo: Integer; FieldNo: Integer; GroupType: Enum "PG Remap Group Type PGR"; OldCode: Code[20]; NewCode: Code[20]; Records: Integer; Result: Enum "PG Remap Result PGR"; MessageText: Text)
    var
        PGRemapLog: Record "PG Remap Log PGR";
    begin
        PGRemapLog.Init();
        PGRemapLog."Run No." := CurrRunNo;
        PGRemapLog."Run Type" := CurrRunType;
        PGRemapLog."Set Code" := CurrSetCode;
        PGRemapLog."Table No." := TableNo;
        PGRemapLog."Field No." := FieldNo;
        PGRemapLog."Group Type" := GroupType;
        PGRemapLog."Old Code" := OldCode;
        PGRemapLog."New Code" := NewCode;
        PGRemapLog.Records := Records;
        PGRemapLog.Result := Result;
        PGRemapLog."Message" := CopyStr(MessageText, 1, MaxStrLen(PGRemapLog."Message"));
        PGRemapLog."Started At" := RunStartedAt;
        PGRemapLog."Run Duration" := CurrentDateTime() - RunStartedAt;
        PGRemapLog."User ID" := CopyStr(UserId(), 1, MaxStrLen(PGRemapLog."User ID"));
        PGRemapLog.Insert();
    end;

    procedure LogMessage(Result: Enum "PG Remap Result PGR"; MessageText: Text)
    var
        NoGroupType: Enum "PG Remap Group Type PGR";
    begin
        LogEntry(0, 0, NoGroupType, '', '', 0, Result, MessageText);
    end;
    #endregion

    #region Setup
    procedure GetSetup(var PGRemapSetup: Record "PG Remap Setup PGR")
    begin
        if not PGRemapSetup.Get() then begin
            PGRemapSetup.Init();
            PGRemapSetup.Insert();
        end;
    end;
    #endregion

}
