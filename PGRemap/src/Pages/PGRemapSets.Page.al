page 58000 "PG Remap Sets PGR"
{
    Caption = 'Posting Group Remap Sets';
    PageType = List;
    SourceTable = "PG Remap Set PGR";
    CardPageId = "PG Remap Set PGR";
    UsageCategory = Administration;
    ApplicationArea = All;
    AdditionalSearchTerms = 'Posting group remap, Смяна на счетоводни групи';
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Sets)
            {
                field("Code"; Rec."Code")
                {
                    ToolTip = 'Specifies the code of the mapping set.';
                }
                field(Description; Rec.Description)
                {
                    ToolTip = 'Specifies a description of the mapping set.';
                }
                field(Status; Rec.Status)
                {
                    ToolTip = 'Specifies the result of the last validation or apply of the set.';
                }
                field("Line Count"; Rec."Line Count")
                {
                    ToolTip = 'Specifies the number of mapping lines.';
                }
                field("Last Valid. Error Count"; Rec."Last Valid. Error Count")
                {
                    ToolTip = 'Specifies the number of errors found by the last validation.';
                }
                field("Last Validated At"; Rec."Last Validated At")
                {
                    ToolTip = 'Specifies when the set was last validated.';
                }
                field("Last Applied At"; Rec."Last Applied At")
                {
                    ToolTip = 'Specifies when the set was last applied.';
                }
            }
        }
    }

    actions
    {
        area(Navigation)
        {
            action(Fields)
            {
                Caption = 'Fields';
                Image = SetupList;
                RunObject = page "PG Remap Fields PGR";
                ToolTip = 'Open the registry of the fields that hold posting group codes.';
            }
            action(Setup)
            {
                Caption = 'Setup';
                Image = Setup;
                RunObject = page "PG Remap Setup PGR";
                ToolTip = 'Open the posting group remap setup.';
            }
            action(Log)
            {
                Caption = 'Log';
                Image = Log;
                RunObject = page "PG Remap Log Entries PGR";
                ToolTip = 'Open the log of all runs.';
            }
        }
        area(Promoted)
        {
            actionref(Fields_Promoted; Fields)
            {
            }
            actionref(Log_Promoted; Log)
            {
            }
        }
    }
}
