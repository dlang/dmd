/* REQUIRED_ARGS: -betterC
   PERMUTE_ARGS:
 */


void test(int ij)
{
    assert(ij);
#line 100 "anotherfile"
    assert(ij,"it is not zero");
}

/*******************************************/
// https://issues.dlang.org/show_bug.cgi?id=18010

void test1()
{
    int[10] a1 = void;
    int[10] a2 = void;
    a1[] = a2[];
}

void test2(int[] a1, int[] a2)
{
    a1[] = a2[];
}

/*******************************************/
// https://issues.dlang.org/show_bug.cgi?id=17843

struct S
{
    double d = 0.0;
    int[] x;
}

/*******************************************/

extern (C) void main()
{
    test(1);
    test18472();
    testRuntimeLowerings();
    test18457();
    test20737();
    test19579();
    ctfeOnly();
    test24442();
}

// https://github.com/dlang/dmd/issues/19579

void test19579()
{
    static void fill(T)(T[] dst, T pattern) pure nothrow @nogc
    {
        dst[] = pattern;
    }

    alias Types(T...) = T;
    static foreach (T; Types!(float, double, real))
    {{
        T[5] a;
        assert(a[0] is T.init);
        fill(a[1 .. $], cast(T) 3.5);
        assert(a[1] == 3.5 && a[4] == 3.5);
        a[1 .. 4] = -0.0;
        assert(a[1] is -cast(T) 0.0 && a[3] is -cast(T) 0.0);
        assert(a[0] is T.init && a[4] == 3.5);
    }}

    static struct Pattern
    {
        int[3] data;
        @disable void opAssign(Pattern);
    }
    Pattern[3] patterns = void;
    fill(patterns[], Pattern([1, 2, 3]));
    assert(patterns[2].data[2] == 3);

    static struct Byte { ubyte b; }
    Byte[5] bytes;
    fill(bytes[1 .. 4], Byte(0xe5));
    assert(bytes[1].b == 0xe5 && bytes[3].b == 0xe5 && bytes[4].b == 0);
    fill(cast(ubyte[]) null, cast(ubyte) 42);

    foreach (n; 4 .. 10)
    {
        ubyte[11] buf;
        fill(buf[1 .. n + 1], 0xe5);
        foreach (x; buf[1 .. n + 1])
            assert(x == 0xe5);
        assert(buf[0] == 0 && buf[n + 1] == 0);
    }

    static struct Pair { ulong lo, hi; }
    Pair[4] pairs;
    fill(pairs[1 .. 3], Pair(0x1122334455667788, 0x99aabbccddeeff00));
    assert(pairs[1].lo == 0x1122334455667788 && pairs[2].hi == 0x99aabbccddeeff00);
    assert(pairs[0].hi == 0 && pairs[3].lo == 0);

    static struct Packet { ubyte[19] data; }
    Packet[4] packets;
    packets[1].data[0] = 42;
    packets[1].data[18] = 23;
    fill(packets[1 .. 3], packets[1]);
    assert(packets[2].data[0] == 42 && packets[2].data[18] == 23);
    assert(packets[0].data[18] == 0 && packets[3].data[0] == 0);

    static union U { ulong a = 1; uint[3] b; }
    U[3] u;
    assert(u[2].a == 1);
    u[] = U(42);
    assert(u[0].a == 42 && u[2].a == 42);

    int[3][2] nested = void;
    nested[] = [1, 2, 3];
    assert(nested[1][1] == 2);
    wchar[4] w;
    assert(w[3] == wchar.init);

    string[2] strings;
    strings[] = "";
    assert(strings[1].ptr !is null);

    version (D_SIMD)
    {
        alias Vec = __vector(float[4]);
        Vec[2] vectors = void;
        fill(vectors[], cast(Vec) 1.5f);
        assert(vectors[1].array[3] == 1.5f);
        vectors[] = cast(Vec) 2.5f;
        assert(vectors[0].array[0] == 2.5f && vectors[1].array[3] == 2.5f);
    }
}

/*******************************************/
// https://github.com/dlang/dmd/issues/24442

extern (C++) class C24442 { int x = 5; }

void test24442()
{
    scope c = new C24442;
    assert(c.x == 5);
}

/*******************************************/
// https://issues.dlang.org/show_bug.cgi?id=17605

extern (C) void test17605()
{
    int a;
    enum bool works = __traits(compiles, { a = 1; });
    a = 1;
}

/*******************************************/
// https://issues.dlang.org/show_bug.cgi?id=18472

void test18472()
{
    version(D_LP64)
    {
        enum b = typeid(size_t) is typeid(ulong);
    }
    else
    {
        enum b = typeid(size_t) is typeid(uint);
    }

    assert(b);
}

/*******************************************/
// https://issues.dlang.org/show_bug.cgi?id=18493

struct S18493
{
    this(this) nothrow { }  // Since this is attributed with `nothrow` there should be no error about using
                            // try-catch with -betterC
    ~this() { }
}

struct S18493_2
{
    S18493 s1;
    S18493 s2;
}

/******************************************************
 * tests to ensure there is sufficient runtime support
 * in imported object.d
 */
mixin template initArray()
{
    static if (is(T == bool))
    {
        T[6] a1 = [true, false, true, true, false, true];
    }
    else static if (is(T == Sint))
    {
        T[6] a1 = [Sint(1), Sint(2), Sint(3), Sint(1), Sint(2), Sint(3)];
    }
    else
    {
        T[6] a1 = [1,2,3,1,2,3];
    }
}

struct Sint
{
    int x;
    this(int v) { x = v;}
}

void testRuntimeLowerings()
{
    // test call to `object.__equals`
    void test__equals(T)()
    {
        mixin initArray;

        assert(a1[0..3] == a1[3..$]);
    }

    test__equals!int;
    test__equals!uint;
    test__equals!long;
    test__equals!ulong;
    test__equals!short;
    test__equals!ushort;
    test__equals!byte;
    test__equals!dchar;
    test__equals!wchar;
    test__equals!ubyte;
    test__equals!char;
    test__equals!(const char);
    test__equals!bool;
    test__equals!Sint;

    // test call to `object.__cmp`
    void test__cmp(T)()
    {
        mixin initArray;

        assert(a1[0..3] >= a1[3..$]);
        assert(a1[0..3] <= a1[3..$]);
    }

    test__cmp!int;
    test__cmp!uint;
    test__cmp!long;
    test__cmp!ulong;
    test__cmp!short;
    test__cmp!ushort;
    test__cmp!byte;
    test__cmp!dchar;
    test__cmp!wchar;
    test__cmp!ubyte;
    test__cmp!char;
    test__cmp!(const char);
    test__cmp!bool;
    test__cmp!Sint;

    // test call to `object.__switch``
    auto s = "abc";
    switch(s)
    {
        case "abc":
            break;
        default:
            break;
    }
}

/**********************************************/
// https://issues.dlang.org/show_bug.cgi?id=18457

__gshared int dtor;

struct S18457
{
    int a = 3;
    ~this() { a = 0; ++dtor; }
}

S18457 myFunction()
{
    S18457 s = S18457();
    return s;
}

void test18457()
{
    {
        S18457 s = myFunction();
        assert(s.a == 3);
        assert(dtor == 0);
    }
    assert(dtor == 1);
}

/**********************************************/
// https://issues.dlang.org/show_bug.cgi?id=20737
int tlsVar;

int test20737()
{
    tlsVar = 123;
    return 0;
}

/*******************************************/
// https://issues.dlang.org/show_bug.cgi?id=22427
void test22427()
{
    if("a" == "a")
        return;

    char[] p;
    auto a = cast(int[])p;
}

void ctfeOnly() {
    static int[] Data = ctfeOnlyArray(1, 2);
}

int[] ctfeOnlyArray(int a, int b) @__ctfe {
    int[] result;

    // Due to @__ctfe this will not codegen and therefore no error to ctfeOnlyAppend
    ctfeOnlyAppend(result, a);
    ctfeOnlyAppend(result, b);

    return result;
}

void ctfeOnlyAppend(ref int[] result, int value) @__ctfe {
    // Due to @__ctfe this will not codegen and therefore no error
    result ~= value;
}
