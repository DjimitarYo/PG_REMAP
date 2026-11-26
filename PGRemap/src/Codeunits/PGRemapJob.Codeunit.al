codeunit 58004 "PG Remap Job PGR"
{
    // Job queue entry for Apply (R15). Parameter String = the set code; empty = the default set of the setup.
    TableNo = "Job Queue Entry";

    trigger OnRun()
    var
        PGRemapSetup: Record "PG Remap Setup PGR";
        PGRemapEngine: Codeunit "PG Remap Engine PGR";
        PGRemapMgt: Codeunit "PG Remap Mgt. PGR";
        SetCode: Code[20];
    begin
        SetCode := CopyStr(Rec."Parameter String".Trim(), 1, MaxStrLen(SetCode));
        if SetCode = '' then begin
            PGRemapMgt.GetSetup(PGRemapSetup);
            PGRemapSetup.TestField("Default Set Code");
            SetCode := PGRemapSetup."Default Set Code";
        end;
        PGRemapEngine.ApplySet(SetCode);
    end;
}
