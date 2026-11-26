codeunit 58005 "PG Remap Events PGR"
{
    // Integration events of the posting group remap tool .
    // The engine raises them through the Raise* procedures; other apps subscribe
    // to add special handling without changing the tool.

    procedure RaiseOnBeforeRemapTable(TableNo: Integer; var Skip: Boolean)
    begin
        OnBeforeRemapTable(TableNo, Skip);
    end;

    procedure RaiseOnAfterRemapRecord(var RecRef: RecordRef)
    begin
        OnAfterRemapRecord(RecRef);
    end;

    [IntegrationEvent(false, false)]
    local procedure OnBeforeRemapTable(TableNo: Integer; var Skip: Boolean)
    begin
    end;

    [IntegrationEvent(false, false)]
    local procedure OnAfterRemapRecord(var RecRef: RecordRef)
    begin
    end;
}
