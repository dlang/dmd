// https://github.com/dlang/dmd/issues/20049
/*
TEST_OUTPUT:
---
fail_compilation/fail20049.d(58): Error: using `synchronized` in `@nogc` destructor `scope ~this() { synchronized(this) { } }` may use the GC
fail_compilation/fail20049.d(67): Error: using `synchronized` in `@nogc` destructor `scope ~this() { synchronized(this.obj) { } }` may use the GC
fail_compilation/fail20049.d(76): Error: using `synchronized` in `@nogc` destructor `~this() { synchronized(this.obj) { } }` may use the GC
fail_compilation/fail20049.d(82): Error: using `synchronized` in `@nogc` destructor `scope synchronized ~this() { }` may use the GC
fail_compilation/fail20049.d(90): Error: using `synchronized` in `@nogc` destructor `scope ~this() { synchronized(this) { } }` may use the GC
fail_compilation/fail20049.d(97): Error: using `synchronized` in `@nogc` function `static ~this` may use the GC
fail_compilation/fail20049.d(103): Error: using `synchronized` in `@nogc` function `_sharedStaticDtor_L100_C1` may use the GC
fail_compilation/fail20049.d(113): Error: `@nogc` function `fail20049.callInferred` cannot call non-@nogc function `fail20049.inferred`
fail_compilation/fail20049.d(108):        and using `synchronized` makes it fail to infer `@nogc`
fail_compilation/fail20049.d(123): Error: `@nogc` function `fail20049.callTmpl` cannot call non-@nogc function `fail20049.tmpl!()`
fail_compilation/fail20049.d(118):        and using `synchronized` makes it fail to infer `@nogc`
fail_compilation/fail20049.d(139): Error: `@nogc` function `fail20049.callOuterS` cannot call non-@nogc destructor `fail20049.OuterS!int.~this`
fail_compilation/fail20049.d(132):        generated `OuterS.~this` is non-@nogc because of the following field's destructors:
fail_compilation/fail20049.d(134):         - InferredS!int inner
fail_compilation/fail20049.d(129):           non-@nogc `InferredS.~this` is declared here
fail_compilation/fail20049.d(149): Error: `@nogc` function `fail20049.callSyncT` cannot call non-@nogc function `fail20049.SyncT!int.fin`
fail_compilation/fail20049.d(144):        and using `synchronized` makes it fail to infer `@nogc`
fail_compilation/fail20049.d(155): Deprecation: using `synchronized` in `@nogc` function `helper` is deprecated
fail_compilation/fail20049.d(156): Error: `@nogc` destructor `fail20049.HelperAbove.~this` cannot call function `fail20049.HelperAbove.helper` which uses deprecated `synchronized`
fail_compilation/fail20049.d(163): Deprecation: using `synchronized` in `@nogc` function `helper` is deprecated
fail_compilation/fail20049.d(162): Error: `@nogc` destructor `fail20049.HelperBelow.~this` cannot call function `fail20049.HelperBelow.helper` which uses deprecated `synchronized`
fail_compilation/fail20049.d(171): Deprecation: using `synchronized` in `@nogc` function `h2` is deprecated
fail_compilation/fail20049.d(169): Error: `@nogc` destructor `fail20049.HelperChain.~this` cannot call function `fail20049.HelperChain.h1` which uses deprecated `synchronized`
fail_compilation/fail20049.d(179): Error: using `synchronized` in `@nogc` delegate `() { synchronized(this.obj) { } }` may use the GC
fail_compilation/fail20049.d(180): Error: using `synchronized` in `@nogc` delegate `() { synchronized(this.obj) { } }` may use the GC
fail_compilation/fail20049.d(182): Error: using `synchronized` in `@nogc` function `local` may use the GC
fail_compilation/fail20049.d(190): Deprecation: using `synchronized` in `@nogc` function `helper` is deprecated
fail_compilation/fail20049.d(196): Error: `@nogc` function `fail20049.callInferredHelperS` cannot call non-@nogc destructor `fail20049.InferredHelperS!int.~this`
fail_compilation/fail20049.d(202): Deprecation: using `synchronized` in `@nogc` function `helper` is deprecated
fail_compilation/fail20049.d(204): Error: `@nogc` destructor `fail20049.InferredWrapC.~this` cannot call function `fail20049.InferredWrapC.wrap!()` which uses deprecated `synchronized`
fail_compilation/fail20049.d(212): Deprecation: using `synchronized` in `@nogc` function `helper` is deprecated
fail_compilation/fail20049.d(210): Error: `@nogc` destructor `fail20049.InferredWrapC2.~this` cannot call function `fail20049.InferredWrapC2.wrap!()` which uses deprecated `synchronized`
fail_compilation/fail20049.d(219): Deprecation: using `synchronized` in `@nogc` function `helper` is deprecated
fail_compilation/fail20049.d(224): Error: `@nogc` function `fail20049.callInferredHelperBelowS` cannot call non-@nogc destructor `fail20049.InferredHelperBelowS!int.~this`
fail_compilation/fail20049.d(240): Deprecation: using `synchronized` in `@nogc` function `helperB` is deprecated
fail_compilation/fail20049.d(230): Error: `@nogc` destructor `fail20049.RecDtor.~this` cannot call function `fail20049.RecDtor.helperA` which uses deprecated `synchronized`
fail_compilation/fail20049.d(249): Deprecation: using `synchronized` in `@nogc` function `helperB` is deprecated
fail_compilation/fail20049.d(258): Error: `@nogc` destructor `fail20049.RecDtorRev.~this` cannot call function `fail20049.RecDtorRev.helperA` which uses deprecated `synchronized`
fail_compilation/fail20049.d(266): Deprecation: using `synchronized` in `@nogc` function `helperB` is deprecated
fail_compilation/fail20049.d(271): Error: `@nogc` function `fail20049.callRecInferredS` cannot call non-@nogc destructor `fail20049.RecInferredS!int.~this`
fail_compilation/fail20049.d(279): Deprecation: using `synchronized` in `@nogc` function `h2` is deprecated
fail_compilation/fail20049.d(284): Error: `@nogc` function `fail20049.callInferredChainDtorS` cannot call non-@nogc destructor `fail20049.InferredChainDtorS!int.~this`
fail_compilation/fail20049.d(292): Deprecation: using `synchronized` in `@nogc` function `sharedHelper` is deprecated
fail_compilation/fail20049.d(291): Error: `@nogc` destructor `fail20049.MultiCaller.~this` cannot call function `fail20049.MultiCaller.sharedHelper` which uses deprecated `synchronized`
fail_compilation/fail20049.d(313): Deprecation: using `synchronized` in `@nogc` function `repeatedTarget` is deprecated
fail_compilation/fail20049.d(305): Error: `@nogc` destructor `fail20049.RepeatedCalls.~this` cannot call function `fail20049.RepeatedCalls.mid` which uses deprecated `synchronized`
---
*/

class C1
{
    ~this() @nogc
    {
        synchronized(this) {}
    }
}

class C2
{
    Object obj;
    ~this() @nogc
    {
        synchronized(obj) {}
    }
}

struct S
{
    Object obj;
    ~this() @nogc
    {
        synchronized(obj) {}
    }
}

synchronized class SyncClass
{
    ~this() @nogc {}
}

class CColon
{
    @nogc:
    ~this()
    {
        synchronized(this) {}
    }
}

static ~this() @nogc
{
    Object obj;
    synchronized(obj) {}
}

shared static ~this() @nogc
{
    Object obj;
    synchronized(obj) {}
}

auto inferred(Object obj)
{
    synchronized(obj) {}
}

void callInferred(Object obj) @nogc
{
    inferred(obj);
}

void tmpl()(Object obj)
{
    synchronized(obj) {}
}

void callTmpl(Object obj) @nogc
{
    tmpl(obj);
}

struct InferredS(T)
{
    Object obj;
    ~this() { synchronized(obj) {} }
}

struct OuterS(T)
{
    InferredS!T inner;
}

void callOuterS() @nogc
{
    OuterS!int x;
}

synchronized class SyncT(T)
{
    final void fin() {}
}

void callSyncT(shared SyncT!int s) @nogc
{
    s.fin();
}

class HelperAbove
{
    Object obj;
    void helper() @nogc { synchronized(obj) {} }
    ~this() @nogc { helper(); }
}

class HelperBelow
{
    Object obj;
    ~this() @nogc { helper(); }
    void helper() @nogc { synchronized(obj) {} }
}

class HelperChain
{
    Object obj;
    ~this() @nogc { h1(); }
    void h1() @nogc { h2(); }
    void h2() @nogc { synchronized(obj) {} }
}

class LambdaDtor
{
    Object obj;
    ~this() @nogc
    {
        (() @nogc { synchronized(obj) {} })();
        auto dg = () @nogc { synchronized(obj) {} };
        dg();
        void local() @nogc { synchronized(obj) {} }
        local();
    }
}

struct InferredHelperS(T)
{
    Object obj;
    void helper() @nogc { synchronized(obj) {} }
    ~this() { helper(); }
}

void callInferredHelperS() @nogc
{
    InferredHelperS!int s;
}

class InferredWrapC
{
    Object obj;
    void helper() @nogc { synchronized(obj) {} }
    auto wrap()() { helper(); }
    ~this() @nogc { wrap(); }
}

class InferredWrapC2
{
    Object obj;
    ~this() @nogc { wrap(); }
    auto wrap()() { helper(); }
    void helper() @nogc { synchronized(obj) {} }
}

struct InferredHelperBelowS(T)
{
    Object obj;
    ~this() { helper(); }
    void helper() @nogc { synchronized(obj) {} }
}

void callInferredHelperBelowS() @nogc
{
    InferredHelperBelowS!int s;
}

class RecDtor
{
    Object obj;
    ~this() @nogc { helperA(1); }
    void helperA(int n) @nogc
    {
        if (n > 0)
            helperB(n - 1);
    }
    void helperB(int n) @nogc
    {
        if (n > 0)
            helperA(n - 1);
        synchronized(obj) {}
    }
}

class RecDtorRev
{
    Object obj;
    void helperB(int n) @nogc
    {
        synchronized(obj) {}
        if (n > 0)
            helperA(n - 1);
    }
    void helperA(int n) @nogc
    {
        if (n > 0)
            helperB(n - 1);
    }
    ~this() @nogc { helperA(1); }
}

struct RecInferredS(T)
{
    Object obj;
    ~this() { helperA(1); }
    void helperA(int n) @nogc { if (n > 0) helperB(n - 1); }
    void helperB(int n) @nogc { if (n > 0) helperA(n - 1); synchronized(obj) {} }
}

void callRecInferredS() @nogc
{
    RecInferredS!int s;
}

struct InferredChainDtorS(T)
{
    Object obj;
    ~this() { h1(); }
    void h1() @nogc { h2(); }
    void h2() @nogc { synchronized(obj) {} }
}

void callInferredChainDtorS() @nogc
{
    InferredChainDtorS!int s;
}

class MultiCaller
{
    Object obj;
    void okNogcBefore() @nogc { sharedHelper(); }
    ~this() @nogc { sharedHelper(); }
    void sharedHelper() @nogc { synchronized(obj) {} }
    void okNogcAfter() @nogc { sharedHelper(); }
}

void callMultiOrdinary(MultiCaller m) @nogc
{
    m.okNogcBefore();
    m.okNogcAfter();
}

class RepeatedCalls
{
    Object obj;
    ~this() @nogc { mid(); }
    void mid() @nogc
    {
        repeatedTarget();
        repeatedTarget();
    }
    void repeatedTarget() @nogc
    {
        synchronized(obj) {}
    }
}
