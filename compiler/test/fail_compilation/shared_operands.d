/* REQUIRED_ARGS: -preview=nosharedaccess
TEST_OUTPUT:
---
fail_compilation/shared_operands.d(107): Error: direct access to shared `c` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(108): Error: direct access to shared `c` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(109): Error: direct access to shared `c` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(110): Error: direct access to shared `c` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(111): Error: direct access to shared `c` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(112): Error: direct access to shared `c` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(113): Error: direct access to shared `c` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(114): Error: direct access to shared `c` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(115): Error: direct access to shared `c` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(116): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(121): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(122): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(123): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(124): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(125): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(126): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(127): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(128): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(129): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(130): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(131): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(132): Error: direct access to shared `sb` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(133): Error: direct access to shared `c` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(134): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(135): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(141): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(142): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(143): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(144): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(149): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(150): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(151): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(152): Error: direct access to shared `lc ? x : x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(157): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(162): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(163): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(172): Error: direct access to shared `this.a` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(172): Error: direct access to shared `this.a` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(173): Error: direct access to shared `this.a` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(182): Error: direct access to shared `this.a` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(182): Error: direct access to shared `this.a` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(191): Error: direct access to shared `this.n` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(191): Error: direct access to shared `this.m` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(198): Error: using the result of a comma expression is not allowed
fail_compilation/shared_operands.d(198): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(213): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(214): Error: direct access to shared `fs` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(215): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(216): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(217): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(218): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(219): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(220): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(221): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(222): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(223): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(224): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(225): Error: direct access to shared `fs.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(230): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(231): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(232): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(233): Error: direct access to shared `fs` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(234): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(235): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(236): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(237): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(238): Error: direct access to shared `x` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(247): Error: direct access to shared `gd` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(248): Error: direct access to shared `this.v` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(249): Error: direct access to shared `this` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(257): Error: direct access to shared `this` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(258): Error: direct access to shared `this` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(268): Error: direct access to shared `__seq_field_0` is not allowed, see `core.atomic`
fail_compilation/shared_operands.d(269): Error: direct access to shared `i` is not allowed, see `core.atomic`
---
*/

// Reading a shared lvalue as a condition or as an operand of
// a unary/binary expression is a read and must go through `core.atomic`.

#line 100

shared bool c;
shared int x;
shared byte sb;

void conditions()
{
    if (c) {}
    while (c) {}
    for (; c;) {}
    do {} while (c);
    assert(c);
    auto a = c ? 1 : 2;
    auto b = !c;
    auto d = c && true;
    auto e = false || c;
    if (x) {}
}

void operands()
{
    auto a = x > 0;
    auto b = 0 <= x;
    auto d = x + 1;
    auto e = 1 - x;
    auto f = x * 2;
    auto g = x / 2;
    auto h = x % 2;
    auto i = x ^^ 2;
    auto j = x & 1;
    auto k = x | 1;
    auto l = x ^ 1;
    auto m = sb + 1;
    auto n = c & true;
    auto o = x is 0;
    auto p = x !is 0;
}

void others(int[] arr)
{
    int y;
    y += x;
    y <<= x;
    auto a = arr[x];
    switch (x) { default: }
}

void branches(bool lc)
{
    int a = lc ? x : 0;
    long b = lc ? x : 0L;
    auto c = (lc ? x : 1) + 1;
    auto d = lc ? x : x;
}

int branchReturn(bool b)
{
    return b ? x : 0;
}

void arrayOps(int[] arr, int[2] st)
{
    arr[] += x;
    st[] *= x;
}

// The result of arithmetic isn't reported, but its operands are
struct S
{
    shared int a;
    void f()
    {
        int k = a * a;
        int l = -a;
    }
}

class C
{
    shared int a;
    int g()
    {
        return a * a;
    }
}

struct P
{
    size_t n, m;
    size_t h() shared
    {
        size_t q = n * m;
        return q;
    }
}

void commaOperand(bool lc)
{
    int a = (lc ? 1 : 2, x) + 1;
}

struct F
{
    int v;
    alias v this;
}

shared F fs;

// The conversion through `alias this` reads a field
void aliasThis(int[] arr, bool lb)
{
    int y;
    y += fs;
    y = y + fs;
    y = arr[fs];
    y = lb ? fs : 0;
    arr[] += fs;
    arr ~= fs;
    auto a = arr[fs .. 2];
    auto b = fs is 1;
    auto c = y < fs;
    auto d = y == fs;
    auto e = fs in [1: 2];
    switch (fs) { default: }
    foreach (i; 0 .. fs) {}
}

void converted(int[] arr, int[F] aa)
{
    auto a = arr[x .. 2];
    auto b = arr[0 .. x];
    auto d = x in [1: 2];
    auto e = fs in aa;
    auto f = arr ~ x;
    auto g = x ~ arr;
    arr ~= x;
    foreach (i; 0 .. x) {}
    foreach_reverse (i; x .. 9) {}
}

class D
{
    int v;
    alias v this;

    // Only the reference in `this` can be compared
    bool a() shared { return this is gd; }
    bool b() shared { return this is 1; }
    shared(D) c() shared { return this; }
}

shared D gd;

struct T
{
    int v;
    bool a(ref shared T t) shared { return this is t; }
    shared(T)* b() shared { return &this; }
}

// Only temporaries of the compiler are exempt
alias Seq(T...) = T;
Seq!(shared int) seq;
struct Tup { Seq!(int, int) t; alias t this; }

void variables()
{
    auto a = seq[0] + 1;
    foreach ((shared i, j); [Tup()]) { auto b = i + 1; }
}
