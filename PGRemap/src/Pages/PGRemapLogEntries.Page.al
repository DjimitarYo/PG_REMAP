page 58004 "PG Remap Log Entries PGR"
{
    Caption = 'Posting Group Remap Log';
    PageType = List;
    SourceTable = "PG Remap Log PGR";
    SourceTableView = sorting("Entry No.") order(descending);
    UsageCategory = History;
    ApplicationArea = All;
    Editable = false;

    layout
    {
        area(Content)
        {
            repeater(Entries)
            {
                field("Run No."; Rec."Run No.")
                {
                    ToolTip = 'Specifies the run.';
                }
                field("Run Type"; Rec."Run Type")
                {
                    ToolTip = 'Specifies the kind of run.';
                }
                field("Set Code"; Rec."Set Code")
                {
                    ToolTip = 'Specifies the mapping set.';
                }
                field(Result; Rec.Result)
                {
                    ToolTip = 'Specifies the result.';
                    StyleExpr = ResultStyle;
                }
                field("Message"; Rec."Message")
                {
                    ToolTip = 'Specifies what happened.';
                }
                field("Table No."; Rec."Table No.")
                {
                    ToolTip = 'Specifies the table.';
                }
                field("Table Name"; Rec."Table Name")
                {
                    ToolTip = 'Specifies the name of the table.';
                }
                field("Field No."; Rec."Field No.")
                {
                    ToolTip = 'Specifies the field.';
                }
                field("Field Name"; Rec."Field Name")
                {
                    ToolTip = 'Specifies the name of the field.';
                }
                field("Group Type"; Rec."Group Type")
                {
                    ToolTip = 'Specifies the kind of posting group.';
                }
                field("Old Code"; Rec."Old Code")
                {
                    ToolTip = 'Specifies the old code (or the first code of a missing posting setup).';
                }
                field("New Code"; Rec."New Code")
                {
                    ToolTip = 'Specifies the new code (or the second code of a missing posting setup).';
                }
                field(Records; Rec.Records)
                {
                    ToolTip = 'Specifies the number of records.';
                }
                field("Started At"; Rec."Started At")
                {
                    ToolTip = 'Specifies when the run started.';
                }
                field("Run Duration"; Rec."Run Duration")
                {
                    ToolTip = 'Specifies how long the run had taken when the entry was written.';
                }
                field("User ID"; Rec."User ID")
                {
                    ToolTip = 'Specifies who ran it.';
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        case Rec.Result of
            Rec.Result::Error:
                ResultStyle := 'Unfavorable';
            Rec.Result::Warning:
                ResultStyle := 'Ambiguous';
            Rec.Result::OK:
                ResultStyle := 'Favorable';
            else
                ResultStyle := 'Standard';
        end;
    end;

    var
        ResultStyle: Text;
}
