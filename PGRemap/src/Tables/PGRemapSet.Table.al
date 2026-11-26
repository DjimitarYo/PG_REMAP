table 58000 "PG Remap Set PGR"
{
    Caption = 'Posting Group Remap Set';
    DataClassification = CustomerContent;
    DrillDownPageId = "PG Remap Sets PGR";
    LookupPageId = "PG Remap Sets PGR";

    fields
    {
        field(1; "Code"; Code[20])
        {
            Caption = 'Code';
            NotBlank = true;
        }
        field(2; Description; Text[100])
        {
            Caption = 'Description';
        }
        field(3; Status; Enum "PG Remap Set Status PGR")
        {
            Caption = 'Status';
            Editable = false;
        }
        field(10; "Last Validated At"; DateTime)
        {
            Caption = 'Last Validated At';
            Editable = false;
        }
        field(11; "Last Validated By"; Code[50])
        {
            Caption = 'Last Validated By';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(12; "Last Valid. Error Count"; Integer)
        {
            Caption = 'Last Validation Errors';
            Editable = false;
        }
        field(13; "Last Valid. Warning Count"; Integer)
        {
            Caption = 'Last Validation Warnings';
            Editable = false;
        }
        field(20; "Last Applied At"; DateTime)
        {
            Caption = 'Last Applied At';
            Editable = false;
        }
        field(21; "Last Applied By"; Code[50])
        {
            Caption = 'Last Applied By';
            DataClassification = EndUserIdentifiableInformation;
            Editable = false;
        }
        field(30; "Last Run No."; Integer)
        {
            Caption = 'Last Run No.';
            Editable = false;
        }
        field(31; "Last Dry Run No."; Integer)
        {
            Caption = 'Last Dry Run No.';
            Editable = false;
        }
        field(32; "Last Modified At"; DateTime)
        {
            Caption = 'Mapping Last Changed At';
            Editable = false;
        }
        field(40; "Error Count"; Integer)
        {
            Caption = 'Error Lines';
            Editable = false;
            FieldClass = FlowField;
            CalcFormula = count("PG Remap Line PGR" where("Set Code" = field("Code"), "Validation Status" = const(Error)));
        }
        field(41; "Warning Count"; Integer)
        {
            Caption = 'Warning Lines';
            Editable = false;
            FieldClass = FlowField;
            CalcFormula = count("PG Remap Line PGR" where("Set Code" = field("Code"), "Validation Status" = const(Warning)));
        }
        field(42; "Line Count"; Integer)
        {
            Caption = 'Lines';
            Editable = false;
            FieldClass = FlowField;
            CalcFormula = count("PG Remap Line PGR" where("Set Code" = field("Code")));
        }
    }

    keys
    {
        key(PK; "Code")
        {
            Clustered = true;
        }
    }

    trigger OnInsert()
    begin
        "Last Modified At" := CurrentDateTime();
    end;

    trigger OnDelete()
    var
        PGRemapLine: Record "PG Remap Line PGR";
    begin
        PGRemapLine.SetRange("Set Code", "Code");
        PGRemapLine.DeleteAll();
    end;
}
