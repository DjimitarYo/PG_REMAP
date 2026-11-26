enum 58004 "PG Remap Valid. Status PGR"
{
    Caption = 'PG Remap Validation Status';
    Extensible = true;

    value(0; "Not Validated")
    {
        Caption = 'Not Validated';
    }
    value(1; "OK")
    {
        Caption = 'OK';
    }
    value(2; "Warning")
    {
        Caption = 'Warning';
    }
    value(3; "Error")
    {
        Caption = 'Error';
    }
}
