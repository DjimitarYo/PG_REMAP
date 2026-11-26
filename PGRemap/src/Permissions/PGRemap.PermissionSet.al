permissionset 58000 "PG Remap PGR"
{
    Assignable = true;
    Caption = 'PG REMAP - Posting group remap';

    Permissions =
        tabledata "PG Remap Set PGR" = RIMD,
        tabledata "PG Remap Line PGR" = RIMD,
        tabledata "PG Remap Field PGR" = RIMD,
        tabledata "PG Remap Log PGR" = RIMD,
        tabledata "PG Remap Setup PGR" = RIMD,
        table "PG Remap Set PGR" = X,
        table "PG Remap Line PGR" = X,
        table "PG Remap Field PGR" = X,
        table "PG Remap Log PGR" = X,
        table "PG Remap Setup PGR" = X,
        codeunit "PG Remap Events PGR" = X,
        codeunit "PG Remap Mgt. PGR" = X,
        codeunit "PG Remap Registry PGR" = X,
        codeunit "PG Remap Engine PGR" = X,
        codeunit "PG Remap Mapping PGR" = X,
        codeunit "PG Remap Job PGR" = X,
        page "PG Remap Sets PGR" = X,
        page "PG Remap Set PGR" = X,
        page "PG Remap Lines PGR" = X,
        page "PG Remap Fields PGR" = X,
        page "PG Remap Log Entries PGR" = X,
        page "PG Remap Setup PGR" = X;
}
