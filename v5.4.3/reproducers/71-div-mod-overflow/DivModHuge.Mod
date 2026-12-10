MODULE DivModHuge; (* DIV and MOD of a HUGEINT near MIN or MAX overflow in SYSTEM_DIV/SYSTEM_MOD *)
IMPORT Out;
VAR x, y: HUGEINT;
BEGIN
  x := MIN(HUGEINT); y := 10;
  Out.Int(x DIV y, 0); Out.String(" (expected -922337203685477581)"); Out.Ln;
  Out.Int(x MOD y, 0); Out.String(" (expected 2)"); Out.Ln;
  x := MIN(HUGEINT) + 9;
  Out.Int(x DIV y, 0); Out.String(" (expected -922337203685477580)"); Out.Ln;
  Out.Int(x MOD y, 0); Out.String(" (expected 1)"); Out.Ln;
  x := MIN(HUGEINT) + 10;
  Out.Int(x DIV y, 0); Out.String(" (expected -922337203685477580)"); Out.Ln;
  Out.Int(x MOD y, 0); Out.String(" (expected 2)"); Out.Ln;
  x := MAX(HUGEINT); y := -2;
  Out.Int(x DIV y, 0); Out.String(" (expected -4611686018427387904)"); Out.Ln;
  Out.Int(x MOD y, 0); Out.String(" (expected -1)"); Out.Ln;
  x := MIN(HUGEINT); y := -3;
  Out.Int(x DIV y, 0); Out.String(" (expected 3074457345618258602)"); Out.Ln;
  Out.Int(x MOD y, 0); Out.String(" (expected -2)"); Out.Ln
END DivModHuge.
