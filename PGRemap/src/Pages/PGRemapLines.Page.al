page 58002 "PG Remap Lines PGR"
{
    Caption = 'Lines';
    PageType = ListPart;
    SourceTable = "PG Remap Line PGR";
    ApplicationArea = All;
    AutoSplitKey = false;
    DelayedInsert = true;

    layout
    {
        area(Content)
        {
            repeater(Lines)
            {
                field("Group Type"; Rec."Group Type")
                {
                    ToolTip = 'Specifies the type of posting group.';
                }
                field("Old Code"; Rec."Old Code")
                {
                    ToolTip = 'Specifies the posting group code that the migrated data holds.';
                    StyleExpr = LineStyle;
                }
                field(Context; Rec.Context)
                {
                    ToolTip = 'Specifies for which records the line applies: All, or only customer-side, vendor-side or G/L account records.';
                }
                field("Context VAT Bus. Code"; Rec."Context VAT Bus. Code")
                {
                    ToolTip = 'Specifies the old VAT business posting group of the record the line applies to. Empty = any.';
                }
                field("New Code"; Rec."New Code")
                {
                    ToolTip = 'Specifies the new posting group code.';

                    trigger OnValidate()
                    var
                        PGRemapMapping: Codeunit "PG Remap Mapping PGR";
                    begin
                        PGRemapMapping.NormalizeLine(Rec);
                    end;

                    trigger OnLookup(var Text: Text): Boolean
                    begin
                        exit(LookupNewCode(Text));
                    end;
                }
                field("Action"; Rec.Action)
                {
                    ToolTip = 'Specifies Map (replace the old code), Keep (the code stays and must exist as a new group) or Skip (the code is knowingly left in the data).';
                }
                field("Validation Status"; Rec."Validation Status")
                {
                    ToolTip = 'Specifies the result of the last validation for the line.';
                    StyleExpr = LineStyle;
                }
                field("Validation Message"; Rec."Validation Message")
                {
                    ToolTip = 'Specifies the errors and warnings of the last validation.';
                    StyleExpr = LineStyle;
                }
                field("Records in Data"; Rec."Records in Data")
                {
                    ToolTip = 'Specifies how many records in the enabled fields the line applied to at the last validation.';
                }
                field(Comment; Rec.Comment)
                {
                    ToolTip = 'Specifies a comment.';
                }
            }
        }
    }

    trigger OnAfterGetRecord()
    begin
        case Rec."Validation Status" of
            Rec."Validation Status"::Error:
                LineStyle := 'Unfavorable';
            Rec."Validation Status"::Warning:
                LineStyle := 'Ambiguous';
            else
                LineStyle := 'Standard';
        end;
    end;

    var
        LineStyle: Text;

    local procedure LookupNewCode(var Text: Text): Boolean
    var
        CustomerPostingGroup: Record "Customer Posting Group";
        VendorPostingGroup: Record "Vendor Posting Group";
        InventoryPostingGroup: Record "Inventory Posting Group";
        GenBusinessPostingGroup: Record "Gen. Business Posting Group";
        GenProductPostingGroup: Record "Gen. Product Posting Group";
        VATBusinessPostingGroup: Record "VAT Business Posting Group";
        VATProductPostingGroup: Record "VAT Product Posting Group";
        FAPostingGroup: Record "FA Posting Group";
        BankAccountPostingGroup: Record "Bank Account Posting Group";
        EmployeePostingGroup: Record "Employee Posting Group";
        JobPostingGroup: Record "Job Posting Group";
    begin
        case Rec."Group Type" of
            Rec."Group Type"::Customer:
                if Page.RunModal(0, CustomerPostingGroup) = Action::LookupOK then
                    Text := CustomerPostingGroup.Code;
            Rec."Group Type"::Vendor:
                if Page.RunModal(0, VendorPostingGroup) = Action::LookupOK then
                    Text := VendorPostingGroup.Code;
            Rec."Group Type"::Inventory:
                if Page.RunModal(0, InventoryPostingGroup) = Action::LookupOK then
                    Text := InventoryPostingGroup.Code;
            Rec."Group Type"::"Gen. Business":
                if Page.RunModal(0, GenBusinessPostingGroup) = Action::LookupOK then
                    Text := GenBusinessPostingGroup.Code;
            Rec."Group Type"::"Gen. Product":
                if Page.RunModal(0, GenProductPostingGroup) = Action::LookupOK then
                    Text := GenProductPostingGroup.Code;
            Rec."Group Type"::"VAT Business":
                if Page.RunModal(0, VATBusinessPostingGroup) = Action::LookupOK then
                    Text := VATBusinessPostingGroup.Code;
            Rec."Group Type"::"VAT Product":
                if Page.RunModal(0, VATProductPostingGroup) = Action::LookupOK then
                    Text := VATProductPostingGroup.Code;
            Rec."Group Type"::FA:
                if Page.RunModal(0, FAPostingGroup) = Action::LookupOK then
                    Text := FAPostingGroup.Code;
            Rec."Group Type"::"Bank Account":
                if Page.RunModal(0, BankAccountPostingGroup) = Action::LookupOK then
                    Text := BankAccountPostingGroup.Code;
            Rec."Group Type"::Employee:
                if Page.RunModal(0, EmployeePostingGroup) = Action::LookupOK then
                    Text := EmployeePostingGroup.Code;
            Rec."Group Type"::Job:
                if Page.RunModal(0, JobPostingGroup) = Action::LookupOK then
                    Text := JobPostingGroup.Code;
        end;
        exit(Text <> '');
    end;
}
