enum 58000 "PG Remap Set Status PGR"
{
    Caption = 'PG Remap Set Status';
    Extensible = true;

    value(0; "Open")
    {
        Caption = 'Open';
    }
    value(1; "Validated")
    {
        Caption = 'Validated';
    }
    value(2; "Validated with Errors")
    {
        Caption = 'Validated with Errors';
    }
    value(3; "Applied")
    {
        Caption = 'Applied';
    }
    value(4; "Applied with Errors")
    {
        Caption = 'Applied with Errors';
    }
}
