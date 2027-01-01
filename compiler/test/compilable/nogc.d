// REQUIRED_ARGS: -o-

/***************** Covariance ******************/

class C1
{
    void foo() @nogc;
    void bar();
}

class D1 : C1
{
    override void foo();        // no error
    override void bar() @nogc;  // no error
}

/******************************************/
// __traits(compiles)

static assert(__traits(compiles, new Object()));

void foo_compiles() {}

@nogc void test_compiles()
{
    auto fp = &foo_compiles;
    static assert(!__traits(compiles, foo_compiles()));
    static assert(!__traits(compiles, fp()));
    static assert(!__traits(compiles, (*fp)()));

    static assert(!__traits(compiles, [1,2,3]));
    static assert(!__traits(compiles, [1:1, 2:2]));

    struct Struct {}
    static assert(!__traits(compiles, new int));
    static assert(!__traits(compiles, new Struct()));
    static assert(!__traits(compiles, new Object()));

    int[int] aa;
    static assert( __traits(compiles, aa[0]));
    static assert(!__traits(compiles, (aa[0] = 10)));

    int[] a;
    static assert(!__traits(compiles, a.length = 1));
    static assert(!__traits(compiles, a.length += 1));
    static assert(!__traits(compiles, a.length -= 1));

    static assert(!__traits(compiles, a ~= 1));
    static assert(!__traits(compiles, a ~ a));
}

/******************************************/
// https://issues.dlang.org/show_bug.cgi?id=12630

void test12630() @nogc
{
    // All of these declarations should cause no errors.

    static const ex1 = new Exception("invalid");
  //enum         ex2 = new Exception("invalid");

    static const arr1 = [[1,2], [3, 4]];
    enum         arr2 = [[1,2], [3, 4]];

  //static const aa1 = [1:1, 2:2];
    enum         aa2 = [1:1, 2:2];

  //static const v1 = aa1[1];
    enum         v2 = aa2[1];

    Object o;
    //static const del1 = (delete o).sizeof;
    //enum         del2 = (delete o).sizeof;

    int[] a;
    static const len1 = (a.length = 1).sizeof;
    enum         len2 = (a.length = 1).sizeof;

    static const cata1 = (a ~= 1).sizeof;
    enum         cata2 = (a ~= 1).sizeof;

    static const cat1 = (a ~ a).sizeof;
    enum         cat2 = (a ~ a).sizeof;
}

/******************************************/
// https://issues.dlang.org/show_bug.cgi?id=12642

static if (is(__vector(ulong[2])))
{
    import core.simd;

    ulong2 test12642() @nogc
    {
        return [0, 0];
    }
}

/******************************************/
// https://issues.dlang.org/show_bug.cgi?id=13550

auto foo13550() @nogc
{
    static int[] bar()
    {
        return new int[2];
    }
    return &bar;
}

// https://issues.dlang.org/show_bug.cgi?id=19285

void f(bool cond, string s) @nogc {
    auto inner() { return s; }
    alias Unused1 = typeof(inner); // OK
    alias Unused2 = typeof(&inner); // (Does not) INFERS GC (anymore)
    enum Unused3 = __traits(compiles , &inner);
}

// https://issues.dlang.org/show_bug.cgi?id=24072

version (D_SIMD) void f24072() @nogc
{
    alias int4 = __vector(int[4]);
    int4 b = cast(int4)[1, 2, 3, 4];
    int4 c = cast(int4)[1, 2];
}

// https://github.com/dlang/dmd/issues/22671

bool odd22671(int n)
{
    auto p = new int[n];
    return p.length & 1;
}

char[] test22671(int n) @nogc
{
    import core.stdc.stdlib;

    enum odd3 = odd22671(3); // ok to evaluate constant via CTFE, does not change function attributes
    char[] buf;
    if (__ctfe)
    {
        if (odd22671(n)) // allow calling GC function
            buf = new char[n + 1]; // ~ new char[1]; // ~ char[int].init.values; // some GC operations
    }
    else
    {
        if (n & 1)
            buf = (cast(char*)malloc(n + 1))[0..n];
    }
    if (!buf)
    {
        if (!__ctfe)
        {
            buf = (cast(char*)malloc(n))[0..n];
        }
        else
        {
            return new char[n];
        }
    }
    debug
    {
        buf = new char[0]; // was ok
        if (!buf)
            return new char[2]; // used to be bad
    }
   return buf;
}

struct OpApply { int opApply(int delegate(int) dg); }

int[] opApplyReturn(int n)
{
    foreach (s; OpApply())
        return [s];
    return null;
}

int[] opApplyReturnCtfe(int n) @nogc
{
    if (__ctfe)
    {
        foreach (s; OpApply())
            return [s];
    }
    return null;
}

// Reading an AA literal with a constant key is folded, like an array literal
enum aaFold = [1: 10, 2: 20, 1: 30];
@nogc nothrow int aaFoldInt() { return aaFold[1]; }
@nogc nothrow int aaFoldString() { return ["a": 1, "b": 2]["b"]; }
static assert(aaFoldInt() == 30 && aaFoldString() == 2);
