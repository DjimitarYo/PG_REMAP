page 58003 "PG Remap Fields PGR"
{
    Caption = 'Posting Group Remap Fields';
    PageType = List;
    SourceTable = "PG Remap Field PGR";
    SourceTableView = sorting("Process Order", "Table No.");
    UsageCategory = Administration;
    ApplicationArea = All;
    InsertAllowed = true;

    layout
    {
        area(Content)
        {
            repeater(Fields)
            {
                field("Table No."; Rec."Table No.")
                {
                    ToolTip = 'Specifies the table that holds the posting group code.';
                }
                field("Table Name"; Rec."Table Name")
                {
                    ToolTip = 'Specifies the name of the table.';
                }
                field("Field No."; Rec."Field No.")
                {
                    ToolTip = 'Specifies the field that holds the posting group code.';
                }
                field("Field Name"; Rec."Field Name")
                {
                    ToolTip = 'Specifies the name of the field.';
                }
                field("Group Type"; Rec."Group Type")
                {
                    ToolTip = 'Specifies which kind of posting group the field holds.';
                }
                field(Category; Rec.Category)
                {
                    ToolTip = 'Specifies the kind of data. Group definitions, posting matrices, posted documents, ledger entries and buffers are disabled by default.';
                }
                field(Enabled; Rec.Enabled)
                {
                    ToolTip = 'Specifies whether Validate and Apply process the field.';
                }
                field(Condition; Rec.Condition)
                {
                    ToolTip = 'Specifies a condition on another field of the record (e.g. the line type) that decides whether the field holds this kind of group.';
                }
                field("Condition Field No."; Rec."Condition Field No.")
                {
                    ToolTip = 'Specifies the field the condition is checked on.';
                }
                field("Condition Value"; Rec."Condition Value")
                {
                    ToolTip = 'Specifies the value name (e.g. Item, Fixed Asset, Customer) the condition field must have.';
                }
                field(Side; Rec.Side)
                {
                    ToolTip = 'Specifies whether the record is on the customer or vendor side, which decides which context line of the mapping applies.';
                }
                field("Side Field No."; Rec."Side Field No.")
                {
                    ToolTip = 'Specifies the field (e.g. Account Type, Price Type) that decides the side per record.';
                }
                field("Context VAT Bus. Field No."; Rec."Context VAT Bus. Field No.")
                {
                    ToolTip = 'Specifies the VAT business posting group field of the same record, used for mapping lines with a Context VAT Bus. Code.';
                }
                field("Is Primary Key"; Rec."Is Primary Key")
                {
                    ToolTip = 'Specifies that the field is part of the primary key. Such records are renamed and checked for duplicate keys.';
                }
                field("Process Order"; Rec."Process Order")
                {
                    ToolTip = 'Specifies the order in which tables are processed.';
                }
                field(Source; Rec.Source)
                {
                    ToolTip = 'Specifies whether the field was found by the scan, added from the default list or entered manually.';
                }
            }
        }
    }

    actions
    {
        area(Processing)
        {
            action(LoadFields)
            {
                Caption = 'Load Fields';
                Image = GetEntries;
                ToolTip = 'Find every field in Business Central, LS Central and the extensions that holds a posting group code, and add the default conditional fields. Existing rows keep their Enabled and Process Order.';

                trigger OnAction()
                var
                    PGRemapRegistry: Codeunit "PG Remap Registry PGR";
                begin
                    PGRemapRegistry.LoadFields();
                    CurrPage.Update(false);
                end;
            }
        }
        area(Promoted)
        {
            actionref(LoadFields_Promoted; LoadFields)
            {
            }
        }
    }

    trigger OnNewRecord(BelowxRec: Boolean)
    begin
        Rec.Source := Rec.Source::Manual;
    end;
}
