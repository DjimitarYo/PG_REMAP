page 58001 "PG Remap Set PGR"
{
    Caption = 'Posting Group Remap Set';
    PageType = Document;
    SourceTable = "PG Remap Set PGR";
    ApplicationArea = All;

    layout
    {
        area(Content)
        {
            group(General)
            {
                Caption = 'General';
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
                    StyleExpr = StatusStyle;
                }
                field("Last Valid. Error Count"; Rec."Last Valid. Error Count")
                {
                    ToolTip = 'Specifies the number of errors found by the last validation, incl. errors that do not belong to a line (unmapped codes, duplicate keys). Missing posting setup combinations are warnings (W5).';
                    StyleExpr = ErrorStyle;
                }
                field("Last Valid. Warning Count"; Rec."Last Valid. Warning Count")
                {
                    ToolTip = 'Specifies the number of warnings found by the last validation.';
                }
                field("Last Validated At"; Rec."Last Validated At")
                {
                    ToolTip = 'Specifies when the set was last validated.';
                }
                field("Last Validated By"; Rec."Last Validated By")
                {
                    ToolTip = 'Specifies who last validated the set.';
                }
                field("Last Modified At"; Rec."Last Modified At")
                {
                    ToolTip = 'Specifies when the mapping lines were last changed. Apply needs a validation after this time.';
                }
                field("Last Applied At"; Rec."Last Applied At")
                {
                    ToolTip = 'Specifies when the set was last applied.';
                }
                field("Last Applied By"; Rec."Last Applied By")
                {
                    ToolTip = 'Specifies who last applied the set.';
                }
                field("Last Run No."; Rec."Last Run No.")
                {
                    ToolTip = 'Specifies the log run number of the last run of the set.';
                }
            }
            part(Lines; "PG Remap Lines PGR")
            {
                Caption = 'Lines';
                SubPageLink = "Set Code" = field("Code");
                UpdatePropagation = Both;
            }
        }
    }

    actions
    {
        area(Processing)
        {
            group(Mapping)
            {
                Caption = 'Mapping';
                action(LoadOldCodes)
                {
                    Caption = 'Load Old Codes';
                    Image = GetLines;
                    ToolTip = 'Add a line for every posting group code that exists in a group table or is used in an enabled field and is not in the set yet. Import the mapping from Excel first, so the new codes are known.';

                    trigger OnAction()
                    var
                        PGRemapMapping: Codeunit "PG Remap Mapping PGR";
                    begin
                        PGRemapMapping.LoadOldCodes(Rec."Code");
                        CurrPage.Update(false);
                    end;
                }
                action(ImportFromExcel)
                {
                    Caption = 'Import from Excel';
                    Image = ImportExcel;
                    ToolTip = 'Import mapping lines from Excel. Lines are added or updated by key, never deleted. The export format and the Gap-Fit sheet "Мапинг" are both accepted.';

                    trigger OnAction()
                    var
                        PGRemapMapping: Codeunit "PG Remap Mapping PGR";
                    begin
                        PGRemapMapping.ImportFromExcel(Rec."Code");
                        CurrPage.Update(false);
                    end;
                }
                action(ExportToExcel)
                {
                    Caption = 'Export to Excel';
                    Image = ExportToExcel;
                    ToolTip = 'Export the mapping lines to Excel.';

                    trigger OnAction()
                    var
                        PGRemapMapping: Codeunit "PG Remap Mapping PGR";
                    begin
                        PGRemapMapping.ExportToExcel(Rec."Code");
                    end;
                }
            }
            group(Run)
            {
                Caption = 'Run';
                action(Validate)
                {
                    Caption = 'Validate';
                    Image = CheckList;
                    ToolTip = 'Check the mapping against the data and the new posting setups. Changes no data.';

                    trigger OnAction()
                    var
                        PGRemapEngine: Codeunit "PG Remap Engine PGR";
                    begin
                        PGRemapEngine.ValidateSet(Rec."Code");
                        CurrPage.Update(false);
                    end;
                }
                action(DryRun)
                {
                    Caption = 'Dry Run';
                    Image = TestReport;
                    ToolTip = 'Validate and count, per field, how many records Apply would change. Changes no data.';

                    trigger OnAction()
                    var
                        PGRemapEngine: Codeunit "PG Remap Engine PGR";
                    begin
                        PGRemapEngine.DryRunSet(Rec."Code");
                        CurrPage.Update(false);
                    end;
                }
                action(Apply)
                {
                    Caption = 'Apply';
                    Image = Approve;
                    ToolTip = 'Replace the old codes with the new codes in all enabled fields. Allowed only after a validation without errors.';

                    trigger OnAction()
                    var
                        PGRemapEngine: Codeunit "PG Remap Engine PGR";
                    begin
                        PGRemapEngine.ApplySet(Rec."Code");
                        CurrPage.Update(false);
                    end;
                }
                action(DeleteOldCodes)
                {
                    Caption = 'Delete Old Codes';
                    Image = Delete;
                    ToolTip = 'Delete the old groups that are no longer used anywhere, with their General / VAT / Inventory Posting Setup rows.';

                    trigger OnAction()
                    var
                        PGRemapEngine: Codeunit "PG Remap Engine PGR";
                    begin
                        PGRemapEngine.DeleteOldCodes(Rec."Code");
                        CurrPage.Update(false);
                    end;
                }
            }
        }
        area(Navigation)
        {
            action(ShowLog)
            {
                Caption = 'Show Log';
                Image = Log;
                ToolTip = 'Show the log of the last run of the set.';

                trigger OnAction()
                var
                    PGRemapLog: Record "PG Remap Log PGR";
                begin
                    PGRemapLog.SetRange("Set Code", Rec."Code");
                    if Rec."Last Run No." <> 0 then
                        PGRemapLog.SetRange("Run No.", Rec."Last Run No.");
                    Page.Run(Page::"PG Remap Log Entries PGR", PGRemapLog);
                end;
            }
            action(Fields)
            {
                Caption = 'Fields';
                Image = SetupList;
                RunObject = page "PG Remap Fields PGR";
                ToolTip = 'Open the registry of the fields that hold posting group codes.';
            }
        }
        area(Promoted)
        {
            group(Category_Process)
            {
                actionref(Validate_Promoted; Validate)
                {
                }
                actionref(DryRun_Promoted; DryRun)
                {
                }
                actionref(Apply_Promoted; Apply)
                {
                }
                actionref(ShowLog_Promoted; ShowLog)
                {
                }
            }
            group(Category_Mapping)
            {
                Caption = 'Mapping';
                actionref(LoadOldCodes_Promoted; LoadOldCodes)
                {
                }
                actionref(ImportFromExcel_Promoted; ImportFromExcel)
                {
                }
                actionref(ExportToExcel_Promoted; ExportToExcel)
                {
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        SetStyles();
    end;

    var
        StatusStyle: Text;
        ErrorStyle: Text;

    local procedure SetStyles()
    begin
        StatusStyle := 'Standard';
        case Rec.Status of
            Rec.Status::Validated, Rec.Status::Applied:
                StatusStyle := 'Favorable';
            Rec.Status::"Validated with Errors", Rec.Status::"Applied with Errors":
                StatusStyle := 'Unfavorable';
        end;
        ErrorStyle := 'Standard';
        if Rec."Last Valid. Error Count" <> 0 then
            ErrorStyle := 'Unfavorable';
    end;
}
