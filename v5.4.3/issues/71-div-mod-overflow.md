# DIV and MOD still give wrong results for a 64-bit dividend near MIN or MAX in 5.4.3

*This report was prepared with the help of AI (Claude, by Anthropic). The reproducers were run and the output shown is copied from those runs.*

**Found in voc 5.4.3** (tag `v5.4.3`, commit `2549e4b`). This is
[issue 07](../../issues/07-div-mod-overflow.md), found in v2.1.0, and it is
unchanged in 5.4.3: `SYSTEM_DIV` and `SYSTEM_MOD` in
`src/runtime/SYSTEM.c` are the same code. Issue 07 showed it with
`LONGINT` under `-OC`. Here it is shown with `HUGEINT` under the default
`-O2`, where it turned up in practice.

`MIN(HUGEINT) DIV 10` is 922337203685477579, which is positive. The
quotient is wrong for every dividend within `y - 1` of `MIN(HUGEINT)`,
and for `MAX(HUGEINT)` with a negative divisor. `MIN(HUGEINT) MOD (-3)`
is 2, not -2. The compiler's constant folder divides the same way, so it
still rejects the constant `(-4611686018427387904) * 2` with err 204,
"product too large", although that product is exactly `MIN(HUGEINT)` and
fits.

`__DIV(x, y)` calls `SYSTEM_DIV` whenever `x` or `y` is not positive, so
any program that divides a negative `HUGEINT` can meet this. It was found
in a procedure that turns a `HUGEINT` into decimal digits by taking
`n MOD 10` and `n DIV 10` in a loop. For `MIN(HUGEINT)` the second
quotient came out positive, and the loop then wrote past the end of its
buffer.

## Reproducer

`DivModHuge.Mod`:

```oberon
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
```

`ConstProduct.Mod`, the same as issue 07's:

```oberon
MODULE ConstProduct; (* a constant product equal to MIN(HUGEINT) is rejected as an overflow *)
IMPORT Out;
CONST p = (-4611686018427387904) * 2;      (* -2^63 = MIN(HUGEINT), fits *)
BEGIN
  Out.Int(p, 0); Out.Ln
END ConstProduct.
```

With voc 5.4.3:

```
$ voc -O2 DivModHuge.Mod -m
DivModHuge.Mod  Compiling DivModHuge.  Main program.  1762 chars.
$ ./DivModHuge
922337203685477579 (expected -922337203685477581)
2 (expected 2)
922337203685477580 (expected -922337203685477580)
1 (expected 1)
-922337203685477580 (expected -922337203685477580)
2 (expected 2)
4611686018427387904 (expected -4611686018427387904)
-1 (expected -1)
3074457345618258602 (expected 3074457345618258602)
2 (expected -2)
(exit status 0)
```

`MIN(HUGEINT) + 9`, at `y - 1` above the minimum, is still wrong, and
`MIN(HUGEINT) + 10` is right. The `MOD`s in the first three pairs are
right, but only by luck: for `x = MIN(HUGEINT)`, `SYSTEM_MOD`'s `-x - 1`
wraps around to `MAX(HUGEINT)`, which gives the right remainder.

```
$ voc -O2 ConstProduct.Mod -m
ConstProduct.Mod  Compiling ConstProduct.

ConstProduct.Mod:3:37: error: product too large [err 204 at pos 143]
   3: CONST p = (-4611686018427387904) * 2;      (* -2^63 = MIN(HUGEINT), fits *)
                                          ^


Module compilation failed.
(voc's exit status 1)
```

## Cause and fix

The cause is the one given in issue 07. For a negative `x` and a positive
`y`, `SYSTEM_DIV` returns `-((y-x-1)/y)`, and `y - x - 1` overflows once
`x` is within `y - 1` of the minimum. For a positive `x` and a negative
`y`, `x - y - 1` overflows near the maximum. `SYSTEM_MOD`'s `-x`
overflows for `x = MIN`. `OPB.ConstOp` checks a constant product with
`MIN(SYSTEM.INT64) DIV y`, which is where err 204 comes from.

Issue 07's patch applies to `v5.4.3` unchanged. With it, the functions
take C's truncating quotient and remainder and adjust them by one divisor
when the signs differ. A divisor of -1 is handled first. `voc`'s `make`
builds the compiler and the library and passes the confidence tests.

With the fix, and with `LD_LIBRARY_PATH` pointing at the patched build's
`lib`, because the installed `libvoc-O2.so` is otherwise the one found:

```
$ ./DivModHuge
-922337203685477581 (expected -922337203685477581)
2 (expected 2)
-922337203685477580 (expected -922337203685477580)
1 (expected 1)
-922337203685477580 (expected -922337203685477580)
2 (expected 2)
-4611686018427387904 (expected -4611686018427387904)
-1 (expected -1)
3074457345618258602 (expected 3074457345618258602)
-2 (expected -2)
(exit status 0)
```

```
$ voc -O2 ConstProduct.Mod -m
ConstProduct.Mod  Compiling ConstProduct.  Main program.  415 chars.
$ ./ConstProduct
-9223372036854775808
(exit status 0)
```

The fix is `v5.4.3/patches/0071-SYSTEM_DIV-SYSTEM_MOD-no-overflow-for-a-dividend-nea.patch`.
It is patch 0007's commit, applied with `git am` to tag `v5.4.3` and made
again with `git format-patch`.

## Workaround

Until the fix is in, divide only a non-negative number near the bottom of
the range. To take decimal digits of a negative `n`, start from
`-(n + 1)`, which never overflows, and add the 1 back to the lowest digit,
carrying if it reaches 10.

## Environment

voc v5.4.3 at tag `v5.4.3`, commit `2549e4b` (2026-11-29). The runs
without the fix used the installed "v5.4.3 [2026/12/08]", built from the
release tarball. The runs with it used a clone of the tag with the patch
applied, built with `make`. Both were on Fedora Linux 44, x86_64, gcc
16.2.1.
