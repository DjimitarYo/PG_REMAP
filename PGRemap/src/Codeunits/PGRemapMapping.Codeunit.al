codeunit 58003 "PG Remap Mapping PGR"
{
    // Load Old Codes (R4) and Excel import / export of a mapping set (R5).

    var
        PGRemapMgt: Codeunit "PG Remap Mgt. PGR";
        LoadOldCodesDoneMsg: Label '%1 lines added to set %2.', Comment = '%1 = lines, %2 = set';
        ImportTitleTxt: Label 'Import posting group mapping';
        ExcelFilterTxt: Label 'Excel Files (*.xlsx)|*.xlsx', Locked = true;
        ImportDoneMsg: Label 'Import into set %1 finished: %2 lines added, %3 lines updated, %4 rows skipped.', Comment = '%1 = set, %2 = added, %3 = updated, %4 = skipped';
        MissingColumnsErr: Label 'The sheet must have the columns Group Type, Old Code and New Code in its first row.';
        SheetNameTxt: Label 'Mapping', Locked = true;
        ExportFileNameTxt: Label 'PG Remap %1', Comment = '%1 = set code';
        HdrGroupTypeTxt: Label 'Group Type', Locked = true;
        HdrOldCodeTxt: Label 'Old Code', Locked = true;
        HdrContextTxt: Label 'Context', Locked = true;
        HdrContextVATTxt: Label 'Context VAT Bus. Code', Locked = true;
        HdrNewCodeTxt: Label 'New Code', Locked = true;
        HdrActionTxt: Label 'Action', Locked = true;
        HdrCommentTxt: Label 'Comment', Locked = true;

    #region Load Old Codes (R4)
    procedure LoadOldCodes(SetCode: Code[20])
    var
        PGRemapField: Record "PG Remap Field PGR";
        Ordinal: Integer;
        GroupType: Enum "PG Remap Group Type PGR";
        Added: Integer;
    begin
        Added := 0;
        PGRemapMgt.LoadSet(SetCode);

        // codes of the 11 group tables
        foreach Ordinal in Enum::"PG Remap Group Type PGR".Ordinals() do begin
            GroupType := Enum::"PG Remap Group Type PGR".FromInteger(Ordinal);
            Added += AddCodesOfField(SetCode, PGRemapMgt.GetGroupTableNo(GroupType), PGRemapMgt.GetGroupCodeFieldNo(GroupType), GroupType, 0, '');
        end;

        // codes used in the data but missing in their group table (orphans)
        PGRemapField.SetRange(Enabled, true);
        PGRemapField.SetFilter(Condition, '<>%1', PGRemapField.Condition::"Text Value");
        if PGRemapField.FindSet() then
            repeat
                if not PGRemapMgt.IsGroupTable(PGRemapField."Table No.") then
                    Added += AddCodesOfField(SetCode, PGRemapField."Table No.", PGRemapField."Field No.", PGRemapField."Group Type",
                        PGRemapField."Condition Field No.", PGRemapField."Condition Value");
            until PGRemapField.Next() = 0;

        if GuiAllowed() then
            Message(LoadOldCodesDoneMsg, Added, SetCode);
    end;

    local procedure AddCodesOfField(SetCode: Code[20]; TableNo: Integer; FieldNo: Integer; GroupType: Enum "PG Remap Group Type PGR"; ConditionFieldNo: Integer; ConditionValue: Text): Integer
    var
        RecRef: RecordRef;
        FldRef: FieldRef;
        ExcludeFilter: TextBuilder;
        GroupCode: Code[20];
        Added: Integer;
        Guard: Integer;
    begin
        // distinct values without reading every record: find one, exclude it, find the next
        Added := 0;
        RecRef.Open(TableNo);
        RecRef.SetLoadFields(FieldNo);
        if ConditionFieldNo <> 0 then
            if not SetConditionFilter(RecRef.Field(ConditionFieldNo), ConditionValue) then
                exit(0);
        FldRef := RecRef.Field(FieldNo);
        ExcludeFilter.Append('<>''''');
        repeat
            FldRef.SetFilter(ExcludeFilter.ToText());
            if not RecRef.FindFirst() then
                exit(Added);
            GroupCode := CopyStr(Format(FldRef.Value()), 1, MaxStrLen(GroupCode));
            if AddLineIfNew(SetCode, GroupType, GroupCode) then
                Added += 1;
            ExcludeFilter.Append('&<>' + QuoteFilterValue(GroupCode));
            Guard += 1;
        until Guard > 500;
        exit(Added);
    end;

    local procedure AddLineIfNew(SetCode: Code[20]; GroupType: Enum "PG Remap Group Type PGR"; GroupCode: Code[20]): Boolean
    var
        PGRemapLine: Record "PG Remap Line PGR";
    begin
        if GroupCode = '' then
            exit(false);
        // existing lines are not touched; codes that are already a New Code of the set are not old codes
        if PGRemapMgt.IsOldCode(GroupType, GroupCode) or PGRemapMgt.IsNewCode(GroupType, GroupCode) then
            exit(false);
        PGRemapLine.Init();
        PGRemapLine."Set Code" := SetCode;
        PGRemapLine."Group Type" := GroupType;
        PGRemapLine."Old Code" := GroupCode;
        PGRemapLine.Context := PGRemapLine.Context::All;
        PGRemapLine.Action := PGRemapLine.Action::Map;
        PGRemapLine.Insert(true);
        PGRemapMgt.LoadSet(SetCode);
        exit(true);
    end;

    local procedure SetConditionFilter(FldRef: FieldRef; ValueName: Text): Boolean
    var
        Index: Integer;
        Members: List of [Text];
    begin
        if FldRef.EnumValueCount() > 0 then begin
            for Index := 1 to FldRef.EnumValueCount() do
                if LowerCase(FldRef.GetEnumValueName(Index)) = LowerCase(ValueName) then begin
                    FldRef.SetRange(FldRef.GetEnumValueOrdinal(Index));
                    exit(true);
                end;
            exit(false);
        end;
        Members := FldRef.OptionMembers().Split(',');
        for Index := 1 to Members.Count() do
            if LowerCase(Members.Get(Index)) = LowerCase(ValueName) then begin
                FldRef.SetRange(Index - 1);
                exit(true);
            end;
        exit(false);
    end;

    local procedure QuoteFilterValue(Value: Text): Text
    begin
        exit('''' + Value.Replace('''', '''''') + '''');
    end;
    #endregion

    #region Normalization
    procedure NormalizeLine(var PGRemapLine: Record "PG Remap Line PGR")
    begin
        // a code mapped to itself is a Keep line: it must never be treated as an old code to delete (R13)
        if (PGRemapLine.Action = PGRemapLine.Action::Map) and (PGRemapLine."New Code" <> '') and (PGRemapLine."New Code" = PGRemapLine."Old Code") then
            PGRemapLine.Action := PGRemapLine.Action::Keep;
    end;
    #endregion

    #region Excel (R5)
    procedure ExportToExcel(SetCode: Code[20])
    var
        PGRemapLine: Record "PG Remap Line PGR";
        TempExcelBuffer: Record "Excel Buffer" temporary;
    begin
        TempExcelBuffer.NewRow();
        AddHeader(TempExcelBuffer, HdrGroupTypeTxt);
        AddHeader(TempExcelBuffer, HdrOldCodeTxt);
        AddHeader(TempExcelBuffer, HdrContextTxt);
        AddHeader(TempExcelBuffer, HdrContextVATTxt);
        AddHeader(TempExcelBuffer, HdrNewCodeTxt);
        AddHeader(TempExcelBuffer, HdrActionTxt);
        AddHeader(TempExcelBuffer, HdrCommentTxt);

        PGRemapLine.SetRange("Set Code", SetCode);
        if PGRemapLine.FindSet() then
            repeat
                TempExcelBuffer.NewRow();
                AddText(TempExcelBuffer, EnumValueName(PGRemapLine."Group Type"));
                AddText(TempExcelBuffer, PGRemapLine."Old Code");
                AddText(TempExcelBuffer, ContextName(PGRemapLine.Context));
                AddText(TempExcelBuffer, PGRemapLine."Context VAT Bus. Code");
                AddText(TempExcelBuffer, PGRemapLine."New Code");
                AddText(TempExcelBuffer, ActionName(PGRemapLine.Action));
                AddText(TempExcelBuffer, PGRemapLine.Comment);
            until PGRemapLine.Next() = 0;

        TempExcelBuffer.CreateNewBook(SheetNameTxt);
        TempExcelBuffer.WriteSheet(SheetNameTxt, CompanyName(), UserId());
        TempExcelBuffer.CloseBook();
        TempExcelBuffer.SetFriendlyFilename(StrSubstNo(ExportFileNameTxt, SetCode));
        TempExcelBuffer.OpenExcel();
    end;

    procedure ImportFromExcel(SetCode: Code[20])
    var
        TempExcelBuffer: Record "Excel Buffer" temporary;
        InStr: InStream;
        FileName: Text;
        SheetName: Text;
    begin
        if not UploadIntoStream(ImportTitleTxt, '', ExcelFilterTxt, FileName, InStr) then
            exit;
        SheetName := TempExcelBuffer.SelectSheetsNameStream(InStr);
        if SheetName = '' then
            exit;
        TempExcelBuffer.OpenBookStream(InStr, SheetName);
        TempExcelBuffer.ReadSheet();
        ImportRows(SetCode, TempExcelBuffer);
    end;

    procedure ImportRows(SetCode: Code[20]; var TempExcelBuffer: Record "Excel Buffer" temporary)
    var
        PGRemapLine: Record "PG Remap Line PGR";
        Cells: Dictionary of [Text, Text];
        ColGroup: Integer;
        ColOld: Integer;
        ColContext: Integer;
        ColContextVAT: Integer;
        ColNew: Integer;
        ColAction: Integer;
        ColComment: Integer;
        MaxRow: Integer;
        RowNo: Integer;
        GroupType: Enum "PG Remap Group Type PGR";
        Context: Enum "PG Remap Context PGR";
        ContextText: Text;
        ContextVAT: Code[20];
        OldCode: Code[20];
        Added: Integer;
        Updated: Integer;
        Skipped: Integer;
    begin
        MaxRow := 0;
        if TempExcelBuffer.FindSet() then
            repeat
                Cells.Set(CellKey(TempExcelBuffer."Row No.", TempExcelBuffer."Column No."), TempExcelBuffer."Cell Value as Text");
                if TempExcelBuffer."Row No." > MaxRow then
                    MaxRow := TempExcelBuffer."Row No.";
                if TempExcelBuffer."Row No." = 1 then
                    MatchHeader(TempExcelBuffer."Cell Value as Text", TempExcelBuffer."Column No.", ColGroup, ColOld, ColContext, ColContextVAT, ColNew, ColAction, ColComment);
            until TempExcelBuffer.Next() = 0;
        if (ColGroup = 0) or (ColOld = 0) or (ColNew = 0) then
            Error(MissingColumnsErr);

        for RowNo := 2 to MaxRow do begin
            OldCode := CopyStr(UpperCase(GetCell(Cells, RowNo, ColOld)), 1, MaxStrLen(OldCode));
            if (OldCode = '') or not ParseGroupType(GetCell(Cells, RowNo, ColGroup), GroupType) then
                Skipped += 1
            else begin
                ContextText := GetCell(Cells, RowNo, ColContext);
                Context := ParseContext(ContextText);
                ContextVAT := CopyStr(UpperCase(GetCell(Cells, RowNo, ColContextVAT)), 1, MaxStrLen(ContextVAT));
                if (ContextVAT = '') and ContextText.Contains('=') then
                    ContextVAT := CopyStr(UpperCase(ContextText.Substring(ContextText.LastIndexOf('=') + 1).Trim()), 1, MaxStrLen(ContextVAT));

                if PGRemapLine.Get(SetCode, GroupType, OldCode, Context, ContextVAT) then begin
                    FillLine(PGRemapLine, Cells, RowNo, ColNew, ColAction, ColComment);
                    PGRemapLine.Modify(true);
                    Updated += 1;
                end else begin
                    PGRemapLine.Init();
                    PGRemapLine."Set Code" := SetCode;
                    PGRemapLine."Group Type" := GroupType;
                    PGRemapLine."Old Code" := OldCode;
                    PGRemapLine.Context := Context;
                    PGRemapLine."Context VAT Bus. Code" := ContextVAT;
                    FillLine(PGRemapLine, Cells, RowNo, ColNew, ColAction, ColComment);
                    PGRemapLine.Insert(true);
                    Added += 1;
                end;
            end;
        end;
        if GuiAllowed() then
            Message(ImportDoneMsg, SetCode, Added, Updated, Skipped);
    end;

    local procedure FillLine(var PGRemapLine: Record "PG Remap Line PGR"; var Cells: Dictionary of [Text, Text]; RowNo: Integer; ColNew: Integer; ColAction: Integer; ColComment: Integer)
    begin
        PGRemapLine."New Code" := CopyStr(UpperCase(GetCell(Cells, RowNo, ColNew)), 1, MaxStrLen(PGRemapLine."New Code"));
        PGRemapLine.Action := ParseAction(GetCell(Cells, RowNo, ColAction));
        if ColComment <> 0 then
            PGRemapLine.Comment := CopyStr(GetCell(Cells, RowNo, ColComment), 1, MaxStrLen(PGRemapLine.Comment));
        NormalizeLine(PGRemapLine);
    end;

    local procedure MatchHeader(HeaderText: Text; ColumnNo: Integer; var ColGroup: Integer; var ColOld: Integer; var ColContext: Integer; var ColContextVAT: Integer; var ColNew: Integer; var ColAction: Integer; var ColComment: Integer)
    var
        Header: Text;
    begin
        // English headers of the export, and the Bulgarian headers of the Gap-Fit "Мапинг" sheet
        Header := LowerCase(HeaderText.Trim());
        case true of
            Header = LowerCase(HdrContextVATTxt):
                ColContextVAT := ColumnNo;
            (Header = LowerCase(HdrGroupTypeTxt)) or Header.StartsWith('тип група'):
                ColGroup := ColumnNo;
            (Header = LowerCase(HdrOldCodeTxt)) or Header.StartsWith('стар код'):
                ColOld := ColumnNo;
            (Header = LowerCase(HdrContextTxt)) or Header.StartsWith('контекст'):
                ColContext := ColumnNo;
            (Header = LowerCase(HdrNewCodeTxt)) or Header.StartsWith('нов код'):
                ColNew := ColumnNo;
            (Header = LowerCase(HdrActionTxt)) or Header.StartsWith('действие'):
                ColAction := ColumnNo;
            (Header = LowerCase(HdrCommentTxt)) or Header.StartsWith('коментар'):
                ColComment := ColumnNo;
        end;
    end;

    local procedure ParseGroupType(Value: Text; var GroupType: Enum "PG Remap Group Type PGR"): Boolean
    var
        Names: List of [Text];
        Ordinals: List of [Integer];
        Index: Integer;
    begin
        Names := Enum::"PG Remap Group Type PGR".Names();
        Ordinals := Enum::"PG Remap Group Type PGR".Ordinals();
        for Index := 1 to Names.Count() do
            if LowerCase(Names.Get(Index)) = LowerCase(Value.Trim()) then begin
                GroupType := Enum::"PG Remap Group Type PGR".FromInteger(Ordinals.Get(Index));
                exit(true);
            end;
        exit(false);
    end;

    local procedure ParseContext(Value: Text): Enum "PG Remap Context PGR"
    var
        Context: Enum "PG Remap Context PGR";
        LowerValue: Text;
    begin
        LowerValue := LowerCase(Value);
        case true of
            LowerValue.Contains('customer'), LowerValue.Contains('клиент'):
                exit(Context::Customer);
            LowerValue.Contains('vendor'), LowerValue.Contains('доставчи'):
                exit(Context::Vendor);
            LowerValue.Contains('g/l'):
                exit(Context::"G/L Account");
        end;
        exit(Context::All);
    end;

    local procedure ParseAction(Value: Text): Enum "PG Remap Action PGR"
    var
        RemapAction: Enum "PG Remap Action PGR";
    begin
        case LowerCase(Value.Trim()) of
            'keep', 'запази':
                exit(RemapAction::Keep);
            'skip', 'пропусни':
                exit(RemapAction::Skip);
        end;
        exit(RemapAction::Map);
    end;

    local procedure ContextName(Context: Enum "PG Remap Context PGR"): Text
    begin
        exit(Context.Names().Get(Context.Ordinals().IndexOf(Context.AsInteger())));
    end;

    local procedure ActionName(RemapAction: Enum "PG Remap Action PGR"): Text
    begin
        exit(RemapAction.Names().Get(RemapAction.Ordinals().IndexOf(RemapAction.AsInteger())));
    end;

    local procedure EnumValueName(GroupType: Enum "PG Remap Group Type PGR"): Text
    begin
        exit(GroupType.Names().Get(GroupType.Ordinals().IndexOf(GroupType.AsInteger())));
    end;

    local procedure GetCell(var Cells: Dictionary of [Text, Text]; RowNo: Integer; ColumnNo: Integer): Text
    var
        Value: Text;
    begin
        if ColumnNo = 0 then
            exit('');
        if Cells.Get(CellKey(RowNo, ColumnNo), Value) then
            exit(Value.Trim());
        exit('');
    end;

    local procedure CellKey(RowNo: Integer; ColumnNo: Integer): Text
    begin
        exit(Format(RowNo) + ':' + Format(ColumnNo));
    end;

    local procedure AddHeader(var TempExcelBuffer: Record "Excel Buffer" temporary; Value: Text)
    begin
        TempExcelBuffer.AddColumn(Value, false, '', true, false, false, '', TempExcelBuffer."Cell Type"::Text);
    end;

    local procedure AddText(var TempExcelBuffer: Record "Excel Buffer" temporary; Value: Text)
    begin
        TempExcelBuffer.AddColumn(Value, false, '', false, false, false, '', TempExcelBuffer."Cell Type"::Text);
    end;
    #endregion
}
