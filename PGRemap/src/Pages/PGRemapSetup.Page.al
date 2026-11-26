page 58005 "PG Remap Setup PGR"
{
    Caption = 'Posting Group Remap Setup';
    PageType = Card;
    SourceTable = "PG Remap Setup PGR";
    UsageCategory = Administration;
    ApplicationArea = All;
    InsertAllowed = false;
    DeleteAllowed = false;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';
                field("Default Set Code"; Rec."Default Set Code")
                {
                    ToolTip = 'Specifies the set the job queue applies when the job queue entry has no parameter.';
                }
                field("Commit Per Table"; Rec."Commit Per Table")
                {
                    ToolTip = 'Specifies that Apply commits after each table, so an error in one table does not undo the others (the run ends as Applied with Errors).';
                }
                field("Allow Posted/Ledger Fields"; Rec."Allow Posted/Ledger Fields")
                {
                    ToolTip = 'Specifies that fields of posted documents, ledger entries and buffers may be enabled.';
                }
                field("Registry Changed At"; Rec."Registry Changed At")
                {
                    ToolTip = 'Specifies when the field registry was last changed. Every set must be validated again after this time.';
                }
            }
        }
    }

    trigger OnOpenPage()
    begin
        Rec.Reset();
        if not Rec.Get() then begin
            Rec.Init();
            Rec.Insert();
        end;
    end;
}
