table 58003 "PG Remap Log PGR"
{
    Caption = 'Posting Group Remap Log';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Entry No."; Integer)
        {
            Caption = 'Entry No.';
            AutoIncrement = true;
        }
        field(2; "Run No."; Integer)
        {
            Caption = 'Run No.';
        }
        field(3; "Run Type"; Enum "PG Remap Run Type PGR")
        {
            Caption = 'Run Type';
        }
        field(4; "Set Code"; Code[20])
        {
            Caption = 'Set Code';
        }
        field(5; "Table No."; Integer)
        {
            Caption = 'Table No.';
        }
        field(6; "Table Name"; Text[249])
        {
            Caption = 'Table Name';
            Editable = false;
            FieldClass = FlowField;
            CalcFormula = lookup(AllObjWithCaption."Object Caption" where("Object Type" = const(Table), "Object ID" = field("Table No.")));
        }
        field(7; "Field No."; Integer)
        {
            Caption = 'Field No.';
        }
        field(8; "Field Name"; Text[80])
        {
            Caption = 'Field Name';
            Editable = false;
            FieldClass = FlowField;
            CalcFormula = lookup(Field."Field Caption" where(TableNo = field("Table No."), "No." = field("Field No.")));
        }
        field(9; "Group Type"; Enum "PG Remap Group Type PGR")
        {
            Caption = 'Group Type';
        }
        field(10; "Old Code"; Code[20])
        {
            Caption = 'Old Code';
        }
        field(11; "New Code"; Code[20])
        {
            Caption = 'New Code';
        }
        field(12; Records; Integer)
        {
            Caption = 'Records';
        }
        field(13; Result; Enum "PG Remap Result PGR")
        {
            Caption = 'Result';
        }
        field(14; "Message"; Text[250])
        {
            Caption = 'Message';
        }
        field(15; "Started At"; DateTime)
        {
            Caption = 'Started At';
        }
        field(16; "Run Duration"; Duration)
        {
            Caption = 'Duration';
        }
        field(17; "User ID"; Code[50])
        {
            Caption = 'User ID';
            DataClassification = EndUserIdentifiableInformation;
        }
    }

    keys
    {
        key(PK; "Entry No.")
        {
            Clustered = true;
        }
        key(Run; "Set Code", "Run No.", Result)
        {
        }
        key(RunNo; "Run No.")
        {
        }
    }
}
