table 58001 "PG Remap Line PGR"
{
    Caption = 'Posting Group Remap Line';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Set Code"; Code[20])
        {
            Caption = 'Set Code';
            TableRelation = "PG Remap Set PGR";
            NotBlank = true;
        }
        field(2; "Group Type"; Enum "PG Remap Group Type PGR")
        {
            Caption = 'Group Type';
        }
        field(3; "Old Code"; Code[20])
        {
            Caption = 'Old Code';
            // No TableRelation: old codes may already be deleted from their group table.
        }
        field(4; Context; Enum "PG Remap Context PGR")
        {
            Caption = 'Context';
        }
        field(5; "Context VAT Bus. Code"; Code[20])
        {
            Caption = 'Context VAT Bus. Code';
            // The old VAT Bus. Posting Group of the record; empty = any.
        }
        field(10; "New Code"; Code[20])
        {
            Caption = 'New Code';
            // Checked by Validate against the group table of Group Type, not by TableRelation.
        }
        field(11; "Action"; Enum "PG Remap Action PGR")
        {
            Caption = 'Action';
        }
        field(20; "Validation Status"; Enum "PG Remap Valid. Status PGR")
        {
            Caption = 'Validation Status';
            Editable = false;
        }
        field(21; "Validation Message"; Text[250])
        {
            Caption = 'Validation Message';
            Editable = false;
        }
        field(22; "Records in Data"; Integer)
        {
            Caption = 'Records in Data';
            Editable = false;
        }
        field(30; Comment; Text[250])
        {
            Caption = 'Comment';
        }
    }

    keys
    {
        key(PK; "Set Code", "Group Type", "Old Code", Context, "Context VAT Bus. Code")
        {
            Clustered = true;
        }
        key(NewCode; "Set Code", "Group Type", "New Code")
        {
        }
    }

    trigger OnInsert()
    begin
        TouchSet();
    end;

    trigger OnModify()
    begin
        TouchSet();
    end;

    trigger OnDelete()
    begin
        TouchSet();
    end;

    trigger OnRename()
    begin
        TouchSet();
    end;

    local procedure TouchSet()
    var
        PGRemapSet: Record "PG Remap Set PGR";
    begin
        // Any user change of the mapping makes the last validation stale (R10).
        if PGRemapSet.Get("Set Code") then begin
            PGRemapSet."Last Modified At" := CurrentDateTime();
            PGRemapSet.Modify();
        end;
    end;
}
