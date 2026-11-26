table 58002 "PG Remap Field PGR"
{
    Caption = 'Posting Group Remap Field';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Table No."; Integer)
        {
            Caption = 'Table No.';
            TableRelation = AllObjWithCaption."Object ID" where("Object Type" = const(Table));
        }
        field(2; "Table Name"; Text[249])
        {
            Caption = 'Table Name';
            Editable = false;
            FieldClass = FlowField;
            CalcFormula = lookup(AllObjWithCaption."Object Caption" where("Object Type" = const(Table), "Object ID" = field("Table No.")));
        }
        field(3; "Field No."; Integer)
        {
            Caption = 'Field No.';
            TableRelation = Field."No." where(TableNo = field("Table No."));
        }
        field(4; "Field Name"; Text[80])
        {
            Caption = 'Field Name';
            Editable = false;
            FieldClass = FlowField;
            CalcFormula = lookup(Field."Field Caption" where(TableNo = field("Table No."), "No." = field("Field No.")));
        }
        field(5; "Condition Value"; Text[30])
        {
            // Part of the key: one field may carry several group types depending on a condition
            // (e.g. Sales Line."Posting Group": Type Item = Inventory, Type Fixed Asset = FA).
            Caption = 'Condition Value';
        }
        field(10; "Group Type"; Enum "PG Remap Group Type PGR")
        {
            Caption = 'Group Type';
        }
        field(11; Category; Enum "PG Remap Field Category PGR")
        {
            Caption = 'Category';
        }
        field(12; Condition; Enum "PG Remap Condition PGR")
        {
            Caption = 'Condition';
        }
        field(13; "Condition Field No."; Integer)
        {
            Caption = 'Condition Field No.';
            TableRelation = Field."No." where(TableNo = field("Table No."));
        }
        field(14; Side; Enum "PG Remap Side PGR")
        {
            Caption = 'Side';
        }
        field(15; "Side Field No."; Integer)
        {
            Caption = 'Side Field No.';
            TableRelation = Field."No." where(TableNo = field("Table No."));
        }
        field(16; "Context VAT Bus. Field No."; Integer)
        {
            Caption = 'Context VAT Bus. Field No.';
            TableRelation = Field."No." where(TableNo = field("Table No."));
        }
        field(17; "Is Primary Key"; Boolean)
        {
            Caption = 'Is Primary Key';
        }
        field(20; Enabled; Boolean)
        {
            Caption = 'Enabled';

            trigger OnValidate()
            var
                PGRemapSetup: Record "PG Remap Setup PGR";
            begin
                if not Enabled then
                    exit;
                if not (Category in [Category::"Posted Document", Category::"Ledger Entry", Category::"Buffer/API"]) then
                    exit;
                if not PGRemapSetup.Get() then
                    PGRemapSetup.Init();
                if not PGRemapSetup."Allow Posted/Ledger Fields" then
                    Error(PostedNotAllowedErr, Category, PGRemapSetup.FieldCaption("Allow Posted/Ledger Fields"));
            end;
        }
        field(21; "Process Order"; Integer)
        {
            Caption = 'Process Order';
        }
        field(22; Source; Enum "PG Remap Field Source PGR")
        {
            Caption = 'Source';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Table No.", "Field No.", "Condition Value")
        {
            Clustered = true;
        }
        key(ProcessOrder; "Process Order", "Table No.")
        {
        }
        key(GroupType; "Group Type", Enabled)
        {
        }
    }

    trigger OnInsert()
    begin
        TouchRegistry();
    end;

    trigger OnModify()
    begin
        TouchRegistry();
    end;

    trigger OnDelete()
    begin
        TouchRegistry();
    end;

    trigger OnRename()
    begin
        TouchRegistry();
    end;

    var
        PostedNotAllowedErr: Label 'Fields of category %1 can be enabled only when %2 is on in the Posting Group Remap Setup.', Comment = '%1 = category, %2 = setup field caption';

    local procedure TouchRegistry()
    var
        PGRemapSetup: Record "PG Remap Setup PGR";
    begin
        // A registry change makes the last validation of every set stale (R10).
        if not PGRemapSetup.Get() then begin
            PGRemapSetup.Init();
            PGRemapSetup.Insert();
        end;
        PGRemapSetup."Registry Changed At" := CurrentDateTime();
        PGRemapSetup.Modify();
    end;
}
