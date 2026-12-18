/*
TEST_OUTPUT:
---
Lambda instance
---
*/
// https://github.com/dlang/dmd/issues/20011

template Value(T = int, T* ptr = (T*).init)
{
    alias Type = typeof(ptr);
}

static assert(is(Value!double.Type == double*));
static assert(is(Value!int.Type == int*));

template Array(T, T[2] arr)
{
    enum second = arr[1];
}

static assert(Array!(int, [1, 2]).second == 2);
static assert(Array!(string, ["a", "b"]).second == "b");

template Alias(T = int, alias T* ptr = (T*).init)
{
    alias Type = typeof(ptr);
}

static assert(is(Alias!double.Type == double*));
static assert(is(Alias!int.Type == int*));

__gshared int i;
__gshared double d;

template Typed(T, alias T var)
{
    alias Type = typeof(var);
}

static assert(is(Typed!(int, i).Type == int));
static assert(is(Typed!(double, d).Type == double));
static assert(!__traits(compiles, Typed!(int, d)));

// a lambda default isn't copied, which would make a second instance with the same mangling
template Lambda(alias pred = (a, b) => a == b)
{
    pragma(msg, "Lambda instance");
    bool Lambda(T)(T a, T b) { return pred(a, b); }
}

bool lambda() { return Lambda(1, 2) || Lambda("a", "b"); }
