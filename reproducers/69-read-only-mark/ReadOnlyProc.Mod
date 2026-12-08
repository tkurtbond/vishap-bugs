MODULE ReadOnlyProc; (* the read-only mark "-" on procedures *)
IMPORT Out;
TYPE R = RECORD END;
VAR r: R;

PROCEDURE P-; (* expected err 47: only a variable or a field can be read-only *)
BEGIN
  Out.String("P"); Out.Ln
END P;

PROCEDURE (VAR r: R) M-; (* expected err 47 *)
BEGIN
  Out.String("M"); Out.Ln
END M;

BEGIN
  P; r.M
END ReadOnlyProc.
