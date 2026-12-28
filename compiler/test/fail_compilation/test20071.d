// https://github.com/dlang/dmd/issues/20071

/*
TEST_OUTPUT:
---
fail_compilation/test20071.d(23): Error: function `test20071.Inner!().opEquals` has no `return` statement, but is expected to return a value of type `bool`
fail_compilation/test20071.d(28): Error: template instance `test20071.Inner!()` error instantiating
fail_compilation/test20071.d(37):        instantiated from here: `Outer!()`
fail_compilation/test20071.d(43):        instantiated from here: `nested!()`
fail_compilation/test20071.d(47): Error: return value `""` of type `string` does not match return type `bool`, and cannot be implicitly converted
fail_compilation/test20071.d(53): Error: template instance `test20071.A!()` error instantiating
---
*/

struct Good()
{
    int x() const { return _x; }
    int _x;
}

struct Inner()
{
    bool opEquals(Inner) { }
}

struct Outer()
{
    Inner!() field;
    bool opEquals(Outer) { return field == field; }
}

void test1()
{
    void nested()()
    {
        cast(void) Good!()().x();
        cast(void) Outer!()();
    }

    static assert(!__traits(compiles, nested()));
    static assert(__traits(compiles, Good!()().x()));

    nested();
}

struct A() { B!()* b; bool f() { return b.g(); } }
struct B() { A!()* a; bool g() { return ""; } }

void test2()
{
    void nested()() { cast(void) A!()(); }
    static assert(!__traits(compiles, nested()));
    A!() a;
    a.f();
}
