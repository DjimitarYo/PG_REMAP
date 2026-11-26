enum 58009 "PG Remap Run Type PGR"
{
    Caption = 'PG Remap Run Type';
    Extensible = true;

    value(0; "Validate")
    {
        Caption = 'Validate';
    }
    value(1; "Dry Run")
    {
        Caption = 'Dry Run';
    }
    value(2; "Apply")
    {
        Caption = 'Apply';
    }
    value(3; "Delete Old")
    {
        Caption = 'Delete Old';
    }
}
