table 58004 "PG Remap Setup PGR"
{
    Caption = 'Posting Group Remap Setup';
    DataClassification = CustomerContent;

    fields
    {
        field(1; "Primary Key"; Code[10])
        {
            Caption = 'Primary Key';
        }
        field(2; "Default Set Code"; Code[20])
        {
            Caption = 'Default Set Code';
            TableRelation = "PG Remap Set PGR";
        }
        field(3; "Commit Per Table"; Boolean)
        {
            Caption = 'Commit Per Table';
            InitValue = true;
        }
        field(4; "Allow Posted/Ledger Fields"; Boolean)
        {
            Caption = 'Allow Posted/Ledger Fields';
        }
        field(10; "Registry Changed At"; DateTime)
        {
            Caption = 'Field Registry Changed At';
            Editable = false;
        }
    }

    keys
    {
        key(PK; "Primary Key")
        {
            Clustered = true;
        }
    }
}
