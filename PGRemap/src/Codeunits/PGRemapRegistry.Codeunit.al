codeunit 58001 "PG Remap Registry PGR"
{
    // Load Fields (R1-R3): fills "PG Remap Field PGR" with every place that holds a posting group code.

    var
        PGRemapMgt: Codeunit "PG Remap Mgt. PGR";
        Added: Integer;
        Kept: Integer;
        LoadFieldsDoneMsg: Label 'Load Fields finished: %1 new fields, %2 existing fields kept.', Comment = '%1 = new, %2 = existing';
        NotFoundTxt: Label 'Default field %1.%2 was not found and was skipped.', Comment = '%1 = table, %2 = field';

    procedure LoadFields()
    var
        Ordinal: Integer;
        GroupType: Enum "PG Remap Group Type PGR";
    begin
        Added := 0;
        Kept := 0;
        PGRemapMgt.StartRun('', Enum::"PG Remap Run Type PGR"::Validate);

        // (a) scan of every field related to one of the 11 group tables, in every installed app
        foreach Ordinal in Enum::"PG Remap Group Type PGR".Ordinals() do begin
            GroupType := Enum::"PG Remap Group Type PGR".FromInteger(Ordinal);
            ScanGroupTable(GroupType);
            // the code field of the group table itself
            AddField(PGRemapMgt.GetGroupTableNo(GroupType), PGRemapMgt.GetGroupCodeFieldNo(GroupType), GroupType, '', Enum::"PG Remap Condition PGR"::None, 0, Enum::"PG Remap Field Source PGR"::Scan);
        end;

        // (b) default list of conditional fields the scan cannot find (R2)
        AddDefaultList();

        if GuiAllowed() then
            Message(LoadFieldsDoneMsg, Added, Kept);
    end;

    local procedure ScanGroupTable(GroupType: Enum "PG Remap Group Type PGR")
    var
        "Field": Record "Field";
    begin
        Field.SetRange(RelationTableNo, PGRemapMgt.GetGroupTableNo(GroupType));
        Field.SetRange(Class, Field.Class::Normal);
        Field.SetRange(Type, Field.Type::Code);
        Field.SetFilter(TableNo, '<%1', 2000000000);
        Field.SetFilter(ObsoleteState, '<>%1', Field.ObsoleteState::Removed);
        if Field.FindSet() then
            repeat
                if IsNormalTable(Field.TableNo) and not IsToolTable(Field.TableNo) then
                    AddField(Field.TableNo, Field."No.", GroupType, '', Enum::"PG Remap Condition PGR"::None, 0, Enum::"PG Remap Field Source PGR"::Scan);
            until Field.Next() = 0;
    end;

    local procedure AddDefaultList()
    var
        Condition: Enum "PG Remap Condition PGR";
        GroupType: Enum "PG Remap Group Type PGR";
        LineTables: List of [Text];
        GenJnlTables: List of [Text];
        TableName: Text;
    begin
        // Posting Group on document lines, posted lines and archives: Type Item = Inventory, Type Fixed Asset = FA
        LineTables.AddRange('Sales Line', 'Purchase Line', 'Service Line', 'Sales Shipment Line', 'Sales Invoice Line', 'Sales Cr.Memo Line',
            'Purch. Rcpt. Line', 'Purch. Inv. Line', 'Purch. Cr. Memo Line', 'Sales Line Archive', 'Purchase Line Archive',
            'Return Receipt Line', 'Return Shipment Line', 'Service Shipment Line', 'Service Invoice Line', 'Service Cr.Memo Line');
        foreach TableName in LineTables do begin
            AddDefault(TableName, 'Posting Group', GroupType::Inventory, Condition::"Line Type", 'Type', 'Item');
            AddDefault(TableName, 'Posting Group', GroupType::FA, Condition::"Line Type", 'Type', 'Fixed Asset');
        end;

        // Posting Group on journal lines and the exchange rate adjustment register: by Account Type
        GenJnlTables.AddRange('Gen. Journal Line', 'Standard General Journal Line', 'Posted Gen. Journal Line', 'Exch. Rate Adjmt. Reg.');
        foreach TableName in GenJnlTables do begin
            AddDefault(TableName, 'Posting Group', GroupType::Customer, Condition::"Account Type", 'Account Type', 'Customer');
            AddDefault(TableName, 'Posting Group', GroupType::Vendor, Condition::"Account Type", 'Account Type', 'Vendor');
            AddDefault(TableName, 'Posting Group', GroupType::Employee, Condition::"Account Type", 'Account Type', 'Employee');
            AddDefault(TableName, 'Posting Group', GroupType::"Bank Account", Condition::"Account Type", 'Account Type', 'Bank Account');
            AddDefault(TableName, 'Posting Group', GroupType::FA, Condition::"Account Type", 'Account Type', 'Fixed Asset');
        end;

        // Source Posting Group on item journal lines and value entries: by Source Type
        AddDefault('Item Journal Line', 'Source Posting Group', GroupType::Customer, Condition::"Source Type", 'Source Type', 'Customer');
        AddDefault('Item Journal Line', 'Source Posting Group', GroupType::Vendor, Condition::"Source Type", 'Source Type', 'Vendor');
        AddDefault('Value Entry', 'Source Posting Group', GroupType::Customer, Condition::"Source Type", 'Source Type', 'Customer');
        AddDefault('Value Entry', 'Source Posting Group', GroupType::Vendor, Condition::"Source Type", 'Source Type', 'Vendor');

        // Posting Group on detailed ledger entries
        AddDefault('Detailed Cust. Ledg. Entry', 'Posting Group', GroupType::Customer, Condition::None, '', '');
        AddDefault('Detailed Vendor Ledg. Entry', 'Posting Group', GroupType::Vendor, Condition::None, '', '');
        AddDefault('Detailed Employee Ledger Entry', 'Posting Group', GroupType::Employee, Condition::None, '', '');

        // VAT rate change conversion: From Code / To Code by Type
        AddDefault('VAT Rate Change Conversion', 'From Code', GroupType::"VAT Product", Condition::"Line Type", 'Type', 'VAT Prod. Posting Group');
        AddDefault('VAT Rate Change Conversion', 'From Code', GroupType::"Gen. Product", Condition::"Line Type", 'Type', 'Gen. Prod. Posting Group');
        AddDefault('VAT Rate Change Conversion', 'To Code', GroupType::"VAT Product", Condition::"Line Type", 'Type', 'VAT Prod. Posting Group');
        AddDefault('VAT Rate Change Conversion', 'To Code', GroupType::"Gen. Product", Condition::"Line Type", 'Type', 'Gen. Prod. Posting Group');

        // LS Central infocode subcodes: Trigger Code when Trigger Function = VAT Bus. Post. Grp
        AddDefault('LSC Information Subcode', 'Trigger Code', GroupType::"VAT Business", Condition::"Trigger Function", 'Trigger Function', 'VAT Bus. Post. Grp');

        // Config. template lines: Default Value of lines whose Field ID is a registered group field (group type is read per line)
        AddDefault('Config. Template Line', 'Default Value', GroupType::Customer, Condition::"Text Value", 'Field ID', '');
    end;

    local procedure AddDefault(TableName: Text; FieldName: Text; GroupType: Enum "PG Remap Group Type PGR"; Condition: Enum "PG Remap Condition PGR"; ConditionFieldName: Text; ConditionValue: Text[30])
    var
        NoGroupType: Enum "PG Remap Group Type PGR";
        TableNo: Integer;
        FieldNo: Integer;
        ConditionFieldNo: Integer;
    begin
        TableNo := PGRemapMgt.FindTableNo(TableName);
        FieldNo := PGRemapMgt.FindFieldNo(TableNo, FieldName);
        if ConditionFieldName <> '' then
            ConditionFieldNo := PGRemapMgt.FindFieldNo(TableNo, ConditionFieldName);
        if (FieldNo = 0) or ((ConditionFieldName <> '') and (ConditionFieldNo = 0)) then begin
            PGRemapMgt.LogEntry(TableNo, FieldNo, NoGroupType, '', '', 0, Enum::"PG Remap Result PGR"::Warning, StrSubstNo(NotFoundTxt, TableName, FieldName));
            exit;
        end;
        if Condition <> Condition::None then
            RemoveScanRow(TableNo, FieldNo);
        AddField(TableNo, FieldNo, GroupType, ConditionValue, Condition, ConditionFieldNo, Enum::"PG Remap Field Source PGR"::"Default List");
    end;

    local procedure RemoveScanRow(TableNo: Integer; FieldNo: Integer)
    var
        PGRemapField: Record "PG Remap Field PGR";
    begin
        // A field with a conditional TableRelation (e.g. Sales Line."Posting Group") is found by the scan with the
        // first relation only; the conditional default rows replace that row.
        if PGRemapField.Get(TableNo, FieldNo, '') then
            if PGRemapField.Source = PGRemapField.Source::Scan then
                PGRemapField.Delete(true);
    end;

    local procedure AddField(TableNo: Integer; FieldNo: Integer; GroupType: Enum "PG Remap Group Type PGR"; ConditionValue: Text[30]; Condition: Enum "PG Remap Condition PGR"; ConditionFieldNo: Integer; Source: Enum "PG Remap Field Source PGR")
    var
        PGRemapField: Record "PG Remap Field PGR";
        "Field": Record "Field";
        TableName: Text;
    begin
        if PGRemapField.Get(TableNo, FieldNo, ConditionValue) then begin
            // existing rows keep Enabled and Process Order; refresh the derived attributes only
            Kept += 1;
            exit;
        end;
        if not Field.Get(TableNo, FieldNo) then
            exit;

        TableName := GetTableName(TableNo);
        PGRemapField.Init();
        PGRemapField."Table No." := TableNo;
        PGRemapField."Field No." := FieldNo;
        PGRemapField."Condition Value" := ConditionValue;
        PGRemapField."Group Type" := GroupType;
        PGRemapField.Condition := Condition;
        PGRemapField."Condition Field No." := ConditionFieldNo;
        PGRemapField.Category := GetCategory(TableNo, TableName);
        PGRemapField."Is Primary Key" := Field.IsPartOfPrimaryKey;
        SetSide(PGRemapField, TableName);
        if GroupType = GroupType::"Gen. Business" then
            PGRemapField."Context VAT Bus. Field No." := FindVATBusField(TableNo, FieldNo);
        PGRemapField.Enabled := DefaultEnabled(PGRemapField.Category) and (Field.ObsoleteState = Field.ObsoleteState::No);
        PGRemapField."Process Order" := DefaultProcessOrder(PGRemapField.Category);
        PGRemapField.Source := Source;
        PGRemapField.Insert(true);
        Added += 1;
    end;

    procedure DefaultEnabled(Category: Enum "PG Remap Field Category PGR"): Boolean
    begin
        // R12
        exit(Category in [Category::"Master Data", Category::Template, Category::Setup, Category::"Open Document/Journal"]);
    end;

    local procedure DefaultProcessOrder(Category: Enum "PG Remap Field Category PGR"): Integer
    begin
        case Category of
            Category::"Master Data":
                exit(10);
            Category::Template:
                exit(20);
            Category::Setup:
                exit(30);
            Category::"Open Document/Journal":
                exit(40);
            Category::"Posted Document":
                exit(50);
            Category::"Ledger Entry":
                exit(60);
            Category::"Buffer/API":
                exit(70);
            Category::"Posting Matrix":
                exit(80);
            Category::"Group Definition":
                exit(90);
        end;
        exit(100);
    end;

    local procedure GetCategory(TableNo: Integer; TableName: Text): Enum "PG Remap Field Category PGR"
    var
        Category: Enum "PG Remap Field Category PGR";
    begin
        if PGRemapMgt.IsGroupTable(TableNo) then
            exit(Category::"Group Definition");
        if PGRemapMgt.IsPostingMatrixTable(TableNo) then
            exit(Category::"Posting Matrix");
        if TableNo in [Database::Customer, Database::Vendor, Database::Item, Database::"G/L Account", Database::Resource,
            Database::"Bank Account", Database::"Fixed Asset", Database::"FA Depreciation Book", Database::"FA Subclass",
            Database::Employee, Database::Job, Database::Location, Database::"Item Charge", Database::"Customer Price Group",
            Database::"Alt. Customer Posting Group", Database::"Alt. Vendor Posting Group"]
        then
            exit(Category::"Master Data");
        if TableNo in [Database::"Config. Template Line"] then
            exit(Category::Template);
        if TableName.Contains('Buffer') or TableName.Contains('Entity') or TableName.Contains(' API') then
            exit(Category::"Buffer/API");
        if TableName.EndsWith(' Entry') or TableName.EndsWith(' Ledg. Entry') then
            exit(Category::"Ledger Entry");
        if ContainsAny(TableName, 'Posted |Issued |Pstd. |Archive|Invoice Header|Invoice Line|Inv. Header|Inv. Line|Cr.Memo|Cr. Memo|Shipment Header|Shipment Line|Rcpt. Header|Rcpt. Line|Receipt Header|Receipt Line|LSC Trans. |LSC Transaction') then
            exit(Category::"Posted Document");
        if ContainsAny(TableName, 'Templ.|Template') then
            exit(Category::Template);
        if ContainsAny(TableName, 'Journal Line|Sales Header|Sales Line|Purchase Header|Purchase Line|Service Header|Service Line|Reminder|Finance Charge Memo|Requisition Line|Transfer Header|Transfer Line|Job Planning Line') then
            exit(Category::"Open Document/Journal");
        exit(Category::Setup);
    end;

    local procedure SetSide(var PGRemapField: Record "PG Remap Field PGR"; TableName: Text)
    var
        AccountTypeFieldNo: Integer;
    begin
        // R3: account-type tables decide the side per record
        if PGRemapField.Condition = PGRemapField.Condition::"Account Type" then begin
            PGRemapField.Side := PGRemapField.Side::"From Account Type";
            PGRemapField."Side Field No." := PGRemapField."Condition Field No.";
            exit;
        end;
        if PGRemapField.Condition = PGRemapField.Condition::"Source Type" then begin
            PGRemapField.Side := PGRemapField.Side::"From Account Type";
            PGRemapField."Side Field No." := PGRemapField."Condition Field No.";
            exit;
        end;
        if PGRemapField."Table No." = Database::"Price List Line" then begin
            PGRemapField.Side := PGRemapField.Side::"From Account Type";
            PGRemapField."Side Field No." := PGRemapMgt.FindFieldNo(PGRemapField."Table No.", 'Price Type');
            exit;
        end;
        if ContainsAny(TableName, 'Journal Line|Exch. Rate Adjmt.') then begin
            AccountTypeFieldNo := PGRemapMgt.FindFieldNo(PGRemapField."Table No.", 'Account Type');
            if AccountTypeFieldNo <> 0 then begin
                PGRemapField.Side := PGRemapField.Side::"From Account Type";
                PGRemapField."Side Field No." := AccountTypeFieldNo;
                exit;
            end;
        end;
        if PGRemapField."Table No." = Database::"G/L Account" then begin
            PGRemapField.Side := PGRemapField.Side::"G/L Account";
            exit;
        end;
        if ContainsAny(TableName, 'Vendor|Vend.|Purch|Return Shipment|Requisition') then begin
            PGRemapField.Side := PGRemapField.Side::Vendor;
            exit;
        end;
        // sales side, incl. the price-related VAT Bus. fields of Item, Store and Retail / Sales setup
        if ContainsAny(TableName, 'Customer|Cust.|Sales|Service|Reminder|Fin. Charge|Return Receipt|Price|LSC Store|LSC Retail Setup|LSC POS') or
           (PGRemapField."Table No." = Database::Item)
        then begin
            PGRemapField.Side := PGRemapField.Side::Customer;
            exit;
        end;
        PGRemapField.Side := PGRemapField.Side::None;
    end;

    local procedure FindVATBusField(TableNo: Integer; ExceptFieldNo: Integer): Integer
    var
        "Field": Record "Field";
    begin
        Field.SetRange(TableNo, TableNo);
        Field.SetRange(RelationTableNo, Database::"VAT Business Posting Group");
        Field.SetRange(Class, Field.Class::Normal);
        Field.SetFilter("No.", '<>%1', ExceptFieldNo);
        Field.SetRange(FieldName, 'VAT Bus. Posting Group');
        if Field.FindFirst() then
            exit(Field."No.");
        Field.SetRange(FieldName);
        if Field.FindFirst() then
            exit(Field."No.");
        exit(0);
    end;

    local procedure IsNormalTable(TableNo: Integer): Boolean
    var
        TableMetadata: Record "Table Metadata";
    begin
        if not TableMetadata.Get(TableNo) then
            exit(false);
        if TableMetadata.TableType <> TableMetadata.TableType::Normal then
            exit(false);
        exit(TableMetadata.ObsoleteState <> TableMetadata.ObsoleteState::Removed);
    end;

    local procedure IsToolTable(TableNo: Integer): Boolean
    begin
        exit(TableNo in [Database::"PG Remap Set PGR", Database::"PG Remap Line PGR", Database::"PG Remap Field PGR", Database::"PG Remap Log PGR", Database::"PG Remap Setup PGR"]);
    end;

    local procedure GetTableName(TableNo: Integer): Text
    var
        AllObj: Record AllObj;
    begin
        if AllObj.Get(AllObj."Object Type"::Table, TableNo) then
            exit(AllObj."Object Name");
        exit('');
    end;

    local procedure ContainsAny(Value: Text; Patterns: Text): Boolean
    var
        Pattern: Text;
    begin
        foreach Pattern in Patterns.Split('|') do
            if Value.Contains(Pattern) then
                exit(true);
        exit(false);
    end;
}
