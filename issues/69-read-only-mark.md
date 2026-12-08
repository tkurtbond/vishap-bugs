# A procedure marked read-only compiles to C that gcc rejects

*This report was prepared with the help of AI (Claude, by Anthropic). The reproducers were run and the output shown is copied from those runs.*

voc takes the read-only export mark `-` on a procedure, plain or
type-bound (`PROCEDURE P-;`), which Oberon-2 allows only on a variable or
a record field. The symbol file then exports the procedure as if it were
marked `*`, but the C that voc writes declares the function `export` and
defines it `static`, so gcc rejects the module and voc stops with
`Halt(1)`: the error is gcc's, about the C, with no pointer to the
`-`.

## Reproducer

`ReadOnlyProc.Mod`:

```oberon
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
```

With voc at `master`:

```
$ voc -O2 ReadOnlyProc.Mod -m
ReadOnlyProc.Mod  Compiling ReadOnlyProc.  Main program.  1140 chars.
ReadOnlyProc.c:27:13: error: static declaration of ‘ReadOnlyProc_P’ follows non-static declaration
   27 | static void ReadOnlyProc_P (void)
      |             ^~~~~~~~~~~~~~
ReadOnlyProc.c:24:13: note: previous declaration of ‘ReadOnlyProc_P’ with type ‘void(void)’
   24 | export void ReadOnlyProc_P (void);
      |             ^~~~~~~~~~~~~~
ReadOnlyProc.c:33:13: error: static declaration of ‘ReadOnlyProc_R_M’ follows non-static declaration
   33 | static void ReadOnlyProc_R_M (ReadOnlyProc_R *r, ADDRESS *r__typ)
      |             ^~~~~~~~~~~~~~~~
ReadOnlyProc.c:16:13: note: previous declaration of ‘ReadOnlyProc_R_M’ with type ‘void(ReadOnlyProc_R *, INT64 *)’ {aka ‘void(ReadOnlyProc_R *, long int *)’}
   16 | export void ReadOnlyProc_R_M (ReadOnlyProc_R *r, ADDRESS *r__typ);
      |             ^~~~~~~~~~~~~~~~
C compile and link: gcc -fPIC -g -Wno-stringop-overflow -std=gnu11 -I "<voc>/2/include"   ReadOnlyProc.c   -o ReadOnlyProc   -L"<voc>/lib" -lvoc-O2
-- failed: status 0, exitcode 1.
Terminated by Halt(1). 
(voc's exit status 1)
```

## Cause and fix

Oberon-2 allows the read-only mark "-" only on a variable or a record
field (4: "Variables and record fields marked with "-" in their
declaration are read-only"), but CheckMark took it after any identifier.
On a procedure, plain or type-bound, OPC then declared the C function
export and defined it static, and gcc rejected the module. CheckMark now
takes whether the mark is a procedure's, and "-" there is err 47,
illegally marked identifier, as a mark inside a procedure already is.

On a constant or a type "-" stays a plain export, as voc has always
taken it: its own Platform (StdIn-, StdOut-, StdErr-) and Heap (Module-,
ModuleDesc- and others) are written so.

With the fix:

```
$ voc -O2 ReadOnlyProc.Mod -m
ReadOnlyProc.Mod  Compiling ReadOnlyProc.
   6: PROCEDURE P-; (* expected err 47: only a variable or a field can be read-only *)
                ^
    pos   118  err 47  illegally marked identifier
  11: PROCEDURE (VAR r: R) M-; (* expected err 47 *)
                           ^
    pos   250  err 47  illegally marked identifier
Module compilation failed.
(voc's exit status 1)
```

The fix is `patches/0069-A-procedure-cannot-be-marked-read-only.patch`, a `git format-patch` of one commit.

## Environment

voc v2.1.0 at `master`, commit 9701249a (2026-09-25), built with `make all` on Fedora Linux 44, x86_64, gcc 16.2.1.
