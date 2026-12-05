// https://github.com/dlang/dmd/issues/20049
// REQUIRED_ARGS: -de

/*
TEST_OUTPUT:
---
fail_compilation/deprecate20049.d(16): Deprecation: using `synchronized` in `@nogc` function `syncFunc` is deprecated
fail_compilation/deprecate20049.d(21): Deprecation: using `synchronized` in `@nogc` function `syncMethod` is deprecated
fail_compilation/deprecate20049.d(26): Deprecation: using `synchronized` in `@nogc` function `scopeExitNogc` is deprecated
fail_compilation/deprecate20049.d(31): Deprecation: using `synchronized` in `@nogc` delegate `() { synchronized(obj) { } }` is deprecated
---
*/

void syncFunc(Object obj) @nogc
{
    synchronized(obj) {}
}

synchronized class SyncClass
{
    void syncMethod() @nogc {}
}

void scopeExitNogc(Object obj) @nogc
{
    scope(exit) synchronized(obj) {}
}

void lambdaNogc(Object obj) @nogc
{
    auto dg = () @nogc { synchronized(obj) {} };
    dg();
}
