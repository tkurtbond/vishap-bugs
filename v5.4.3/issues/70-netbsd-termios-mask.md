# On NetBSD, x MOD 2^k does not compile in a module that imports termios

*This report was prepared with the help of AI (Claude, by Anthropic). The reproducer was run and the output shown is copied from those runs.*

**Found in voc 5.4.3** (tag `v5.4.3`, commit `2549e4b`), not in the v2.1.0
that issues 01-69 were found in.

voc writes `x MOD 2^k`, with `k` constant, as SYSTEM.h's two-argument
macro `__MASK(x, m)`. On NetBSD, `<sys/cdefs.h>` has a one-argument
`__MASK(__n)` of its own, defined with no `#ifndef` around it. voc's
generated `termios.h` does `#include_next <termios.h>`, and libc's
`<termios.h>` reaches `<sys/cdefs.h>` (through `<sys/ansi.h>`) after
SYSTEM.h has defined voc's macro, so NetBSD's replaces it. Any such `MOD`
in a module that imports `termios` is then rejected by gcc, and `make`
stops at `src/tools/none`: voc 5.4.3 does not build on NetBSD.

## Reproducer

`MaskUse.Mod`:

```oberon
MODULE MaskUse; (* x MOD 8 in a module that imports termios *)
IMPORT termios, Out;
VAR x: INTEGER; t: termios.Termios;
BEGIN
  t := NIL; x := 13;
  Out.Int(x MOD 8, 0); Out.Ln
END MaskUse.
```

With voc at `v5.4.3`, built with `gmake` in the source tree (the compiler
and library are built before `make` stops, below):

```
$ voc -O2 MaskUse.Mod -m
MaskUse.Mod  Compiling MaskUse.  Main program.  612 chars.
MaskUse.c: In function 'main':
MaskUse.c:35:37: error: macro "__MASK" passed 2 arguments, but takes just 1
   35 |         Out_Int(__MASK(MaskUse_x, -8), 0);
      |                                     ^
In file included from /usr/include/sys/common_ansi.h:35,
                 from /usr/include/amd64/ansi.h:3,
                 from /usr/include/sys/ansi.h:35,
                 from /usr/include/termios.h:37,
                 from <voc>/2/include/termios.h:28,
                 from MaskUse.c:11:
/usr/include/sys/cdefs.h:663: note: macro "__MASK" defined here
  663 | #define __MASK(__n)     (__BIT(__n) - 1)
      | 
MaskUse.c:35:17: error: '__MASK' undeclared (first use in this function)
   35 |         Out_Int(__MASK(MaskUse_x, -8), 0);
      |                 ^~~~~~
MaskUse.c:35:17: note: each undeclared identifier is reported only once for each function it appears in
C compile and link: gcc -fPIC -g -I "<voc>/2/include"   MaskUse.c   -o MaskUse   -L"<voc>/lib" -lvoc-O2
-- failed: status 0, exitcode 1.
Terminated by Halt(1). 
(voc's exit status 1)
```

voc's own build stops the same way, at `none.Mod`:

```
$ gmake
...
<src>/src/tools/none/none.Mod  Compiling none.  Main program.  119634 chars.
none.c: In function 'none_Col':
none.c:544:65: error: macro "__MASK" passed 2 arguments, but takes just 1
  544 |                                 col = (col + 8) - __MASK(col, -8);
      |                                                                 ^
In file included from /usr/include/sys/common_ansi.h:35,
                 from /usr/include/amd64/ansi.h:3,
                 from /usr/include/sys/ansi.h:35,
                 from /usr/include/termios.h:37,
                 from <src>/install/2/include/termios.h:28,
                 from none.c:22:
/usr/include/sys/cdefs.h:663: note: macro "__MASK" defined here
  663 | #define __MASK(__n)     (__BIT(__n) - 1)
...
```

and the same errors follow for `none_PosAtCol` (line 568) and
`none_ToTerminal` (lines 774-790).

## Cause and fix

termios's generated header forwards to libc's `<termios.h>` (its
`ANativeHeader` procedures), and on NetBSD that is the first header to
include `<sys/cdefs.h>`: SYSTEM.h includes no system header when the
compiler is gcc or clang. `<sys/cdefs.h>` line 663 then redefines
`__MASK`, and every later `__MASK(x, m)` in the module is a call of
NetBSD's macro with one argument too many.

termios's header now undefines `__MASK` after the `#include_next` and
defines SYSTEM.h's again. Any other libc header that reached
`<sys/cdefs.h>` for the first time after SYSTEM.h would do the same; a
name of voc's own for the macro (in OPC and SYSTEM.h) would end that
everywhere, but needs a larger change.

With the fix:

```
$ voc -O2 MaskUse.Mod -m
MaskUse.Mod  Compiling MaskUse.  Main program.  612 chars.
$ ./MaskUse
5
(exit status 0)
```

and `gmake` builds `none` and goes on. (It then stops at the confidence
tests, which need Python 3, absent on this host; that is unrelated.)

The fix is `v5.4.3/patches/0070-termios-keep-SYSTEM.h-s-__MASK-on-NetBSD.patch`,
a `git format-patch` of one commit against tag `v5.4.3`, not against the
`9701249a` of patches 0001-0069.

## Environment

voc v5.4.3 at tag `v5.4.3`, commit `2549e4b` (2026-11-29), from the
release tarball, built with `gmake` on NetBSD 11.0 amd64, gcc (nb3
20260326) 12.5.0. Linux, OpenBSD and FreeBSD do not define `__MASK` and
are not affected.
