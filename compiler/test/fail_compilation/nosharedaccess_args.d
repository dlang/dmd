/* REQUIRED_ARGS: -preview=nosharedaccess
TEST_OUTPUT:
---
fail_compilation/nosharedaccess_args.d(136): Error: direct access to shared `gi` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(137): Error: direct access to shared `gi` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(138): Error: direct access to shared `s.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(139): Error: direct access to shared `s.array[0]` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(140): Error: direct access to shared `(*p).value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(141): Error: direct access to shared `gc.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(142): Error: direct access to shared `gc` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(144): Error: direct access to shared `e.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(145): Error: direct access to shared `e.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(146): Error: direct access to shared `e.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(147): Error: direct access to shared `e.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(148): Error: direct access to shared `e.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(149): Error: direct access to shared `e.e` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(150): Error: direct access to shared `(*pe).value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(151): Error: direct access to shared `e.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(152): Error: direct access to shared `e.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(154): Error: direct access to shared `*pi` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(155): Error: direct access to shared `*pi` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_args.d(156): Error: direct access to shared `slice[0]` is not allowed, see `core.atomic`
---
*/

// The implicit conversion to an unshared parameter type must not hide the read.
#line 100
void byVal(int);
void byConst(const int);
void byLong(long);
void byLazy(lazy int);
void byShared(shared int);
void byEnum(const E);
void byObject(shared Object);

enum E { a }

struct S
{
    int value;
    int[2] array;
    static void staticMethod(const int);
    void method(const int) const;
}

struct Explicit
{
    shared int value;
    shared E e;
    static void staticMethod(const int);
    void method(const int) const;
}

class C
{
    int value;
}

shared int gi;
shared C gc;

void test(ref shared S s, shared(S)* p, ref Explicit e, Explicit* pe, shared(int)* pi, shared(int)[] slice)
{
    byVal(gi);
    byLong(gi);
    byVal(s.value);
    byVal(s.array[0]);
    byVal(p.value);
    byVal(gc.value);
    byObject(gc);

    byVal(e.value);
    byConst(e.value);
    byLong(e.value);
    byLazy(e.value);
    byShared(e.value);
    byEnum(e.e);
    byVal(pe.value);
    e.staticMethod(e.value);
    e.method(e.value);

    byVal(*pi);
    byLong(*pi);
    byVal(slice[0]);
}
