// https://github.com/dlang/dmd/issues/20049
/*
REQUIRED_ARGS: -verrors=simple
TEST_OUTPUT:
---
compilable/deprecate20049.d(21): Deprecation: using `synchronized` in `@nogc` function `sharedCleanHelper` is deprecated
compilable/deprecate20049.d(46): Deprecation: using `synchronized` in `@nogc` function `specGlobalHelper` is deprecated
---
*/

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
