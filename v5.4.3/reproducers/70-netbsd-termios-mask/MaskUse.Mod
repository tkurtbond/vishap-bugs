MODULE MaskUse; (* x MOD 8 in a module that imports termios *)
IMPORT termios, Out;
VAR x: INTEGER; t: termios.Termios;
BEGIN
  t := NIL; x := 13;
  Out.Int(x MOD 8, 0); Out.Ln
END MaskUse.
