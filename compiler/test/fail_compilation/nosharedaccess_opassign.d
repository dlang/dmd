/* REQUIRED_ARGS: -preview=nosharedaccess
TEST_OUTPUT:
---
fail_compilation/nosharedaccess_opassign.d(126): Error: direct access to shared `gs` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_opassign.d(127): Error: direct access to shared `gc` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_opassign.d(128): Error: direct access to shared `gp` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_opassign.d(129): Error: direct access to shared `rp` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_opassign.d(130): Error: direct access to shared `array` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_opassign.d(133): Error: direct access to shared `gi` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_opassign.d(134): Error: direct access to shared `gi` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_opassign.d(137): Error: direct access to shared `aa[0]` is not allowed, see `core.atomic`
---
*/

#line 100
struct S
{
    int value;
    void opAssign(int) shared {}
}

struct Plain
{
    int value;
}

class C
{
    void opAssign(int) shared {}
}

shared S gs;
shared Plain gp;
shared C gc;
shared(S)[int] aa;
shared int gi;
shared S[2] array;

void test(ref shared Plain rp)
{
    // `opAssign` doesn't accept these, so they are plain assignments
    gs = S(1);
    gc = null;
    gp = Plain(1);
    rp = Plain(1);
    array = S.init;

    // The right-hand side is read before `opAssign` is called
    gs = gi;
    gc = gi;

    // This may insert an element first
    aa[0] = 1;
}
