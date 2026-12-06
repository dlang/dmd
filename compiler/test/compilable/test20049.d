// https://github.com/dlang/dmd/issues/20049
module compilable.test20049;

import core.thread : ThreadBase;

class C
{
    Object o;

    ~this() @nogc
    {
        if (__ctfe)
        {
            synchronized(this) {}
            synchronized(o) {}
        }
        debug
        {
            synchronized(o) {}
        }
        synchronized {}
    }
}

struct InferredS(T)
{
    Object o;
    ~this() { synchronized(o) {} }
}

class InferredC(T)
{
    Object o;
    ~this() { synchronized(o) {} }
}

static assert(!__traits(compiles, () { class Bad { ~this() @nogc { synchronized(this) {} } } }()));
static assert(!__traits(compiles, () @nogc { Object o; class Bad { ~this() @nogc { synchronized(o) {} } } }()));
static assert(!__traits(compiles, () @nogc { struct Bad { Object o; ~this() @nogc { synchronized(o) {} } } }()));
static assert(!__traits(compiles, () @nogc { synchronized class Bad { ~this() @nogc {} } }()));
static assert(!__traits(compiles, () @nogc { InferredS!int s; }));
static assert(!__traits(compiles, () @nogc { scope c = new InferredC!int; }));
static assert(!__traits(compiles, () @nogc { Object o; void nested() { synchronized(o) {} } nested(); }));
static assert(!__traits(compiles, () @nogc { auto fn = (Object o) { synchronized(o) {} }; fn(null); }));
static assert(!__traits(compiles, () { class Bad { Object o; void helper() @nogc { synchronized(o) {} } ~this() @nogc { helper(); } } }()));
static assert(!__traits(compiles, () { class Bad { Object o; ~this() @nogc { h1(); } void h1() @nogc { h2(); } void h2() @nogc { synchronized(o) {} } } }()));
static assert(!__traits(compiles, () { class Bad { Object o; ~this() @nogc { (() @nogc { synchronized(o) {} })(); } } }()));
static assert(!__traits(compiles, () { class Bad { Object o; ~this() @nogc { auto dg = () @nogc { synchronized(o) {} }; dg(); } } }()));
static assert(!__traits(compiles, () { class Bad { Object o; ~this() @nogc { wrap(); } auto wrap()() { helper(); } void helper() @nogc { synchronized(o) {} } } }()));
static assert(!__traits(compiles, () { Object o; class Bad { ~this() @nogc { localHelper(); } } void localHelper() @nogc { synchronized(o) {} } }()));
static assert(!__traits(compiles, () @nogc { struct SH(T) { Object o; ~this() { helper(); } void helper() @nogc { synchronized(o) {} } } SH!int s; }()));
static assert(!__traits(compiles, () @nogc { struct SH(T) { Object o; void helper() @nogc { synchronized(o) {} } ~this() { helper(); } } SH!int s; }));

auto inferTraitsDtor()
{
    return __traits(compiles, () { class Bad { ~this() @nogc { synchronized(this) {} } } }());
}
static assert(!inferTraitsDtor());
static assert(__traits(isSame, inferTraitsDtor, inferTraitsDtor));
static void checkInferIsNogc() @nogc
{
    auto b = inferTraitsDtor();
    assert(!b);
}

void checkThreadBaseNogc(ThreadBase tb) @safe @nogc
{
    auto i = tb.id;
    auto n = tb.name;
    tb.name = n;
    auto d = tb.isDaemon;
    tb.isDaemon = d;
}

// Regression: explicit @nogc methods called from an extern(C++) destructor before their
// bodies run must still infer pure/@safe normally (e.g. core.stdcpp.string.basic_string on x86).
extern (C++) struct CppAttrDtor(T)
{
    T* ptr;
    @nogc const(T)* opIndex() const pure @safe { return asArray(); }
    @nogc ~this() { tidy(); }
    @nogc void tidy() { auto p = getData(); }
    @nogc const(T)* asArray() const { return getData(); }
    @nogc const(T)* getData() const { return ptr; }
}

const(int)* testCppAttrDtor(ref const CppAttrDtor!int s) pure @safe @nogc
{
    return s[];
}

void testCppAttrDtorCall() @nogc
{
    CppAttrDtor!int s;
    auto p = s[];
}

// Regression: Pass-1 wrapDtorInExternD must not force semantic2/3 of explicit @nogc helpers
// before module-level static if declarations complete (e.g. OutBuffer/FileMapping on Win32).
enum TestStaticIfVer = 0x500;

extern (C++) struct EarlyExternDtor
{
    @nogc ~this() { dtorImpl(); }
    @nogc void dtorImpl() { forwardStaticIfFn(); }
}

static if (TestStaticIfVer >= 0x500)
{
    void forwardStaticIfFn() @nogc {}
}

void testEarlyExternDtor() @nogc
{
    EarlyExternDtor e;
}

// Regression: checkNogc on non-destructor explicit @nogc callees must not force premature
// semantic3 into mutual recursion with auto-return / purity inference (e.g. _d_pow / frexp).
auto recPowSim(T)(T x, int n)
{
    return n <= 0 ? cast(T) 1.0 : helperPowImpl(n);
}

double helperPowImpl(int n) pure @nogc
{
    return n <= 0 ? 1.0 : expSim(n);
}

double expSim(int n) pure @nogc
{
    return frexpSim!double(n);
}

T frexpSim(T)(int n) pure @nogc
{
    return n > 0 ? recPowSim!T(cast(T) 2.0, -n) : cast(T) 1.0;
}

void testPowCycle() pure @nogc
{
    auto v = recPowSim!double(2.0, 1);
    assert(v == 1.0);
}

// Recursive helper cycle inside __traits(compiles) must still be caught cleanly.
static assert(!__traits(compiles, () {
    class BadRec
    {
        Object o;
        ~this() @nogc { hA(1); }
        void hA(int n) @nogc { if (n > 0) hB(n - 1); }
        void hB(int n) @nogc { if (n > 0) hA(n - 1); synchronized(o) {} }
    }
}()));

// Multiple callers: ordinary @nogc callers of a synchronized helper must remain @nogc
// and compile cleanly (deprecation only, no error).
void ordinaryCallerAbove() @nogc
{
    sharedCleanHelper();
}

void sharedCleanHelper() @nogc
{
    Object o;
    synchronized(o) {}
}

void ordinaryCallerBelow() @nogc
{
    sharedCleanHelper();
}

void ordinaryTransitiveCaller() @nogc
{
    ordinaryCallerBelow();
}

// Template isolation: per-instantiation state must not leak across instantiations.
struct PolySync(T)
{
    Object o;
    void act() @nogc
    {
        static if (is(T == int))
            synchronized(o) {}
    }
    ~this() @nogc { act(); }
}

static assert(!__traits(compiles, () { PolySync!int p; }()));
static assert(__traits(compiles, () { PolySync!double p; }()));

void usePolyDouble() @nogc
{
    PolySync!double p;
}

// Speculative template instantiation inside __traits(compiles) must not attach
// deferred caller edges onto a non-speculative module-level function compiled later.
struct SpecLeakTest(T)
{
    ~this() @nogc { specGlobalHelper(); }
}

static assert(__traits(compiles, () { SpecLeakTest!int x; }()));

void specGlobalHelper() @nogc
{
    Object o;
    synchronized(o) {}
}

// Template with inferred dtor calling helper declared below: helper stays @nogc while dtor loses @nogc.
struct BoxSpec(T)
{
    Object o;
    ~this() { helper(); }
    void helper() @nogc { synchronized(o) {} }
}

static assert(__traits(compiles, () @nogc { (cast(BoxSpec!int*) null).helper(); }()));
static assert(!__traits(compiles, () @nogc { BoxSpec!int b; }()));
