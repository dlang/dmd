// https://github.com/dlang/dmd/issues/20071

/*
TEST_OUTPUT:
---
fail_compilation/test20071.d(21): Error: function `test20071.Inner!().opEquals` has no `return` statement, but is expected to return a value of type `bool`
fail_compilation/test20071.d(26): Error: template instance `test20071.Inner!()` error instantiating
fail_compilation/test20071.d(35):        instantiated from here: `Outer!()`
fail_compilation/test20071.d(41):        instantiated from here: `nested!()`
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

void main()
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
