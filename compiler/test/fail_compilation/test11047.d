/*
TEST_OUTPUT:
---
fail_compilation/test11047.d(25): Error: cannot index null array `a`
fail_compilation/test11047.d(28):        called from here: `f()`
fail_compilation/test11047.d(13): Error: value of `x` is not known at compile time
fail_compilation/test11047.d(13): Error: value of `x` is not known at compile time
---
*/
// https://issues.dlang.org/show_bug.cgi?id=11047

int x;
@(++x, ++x) void foo(){}

@safe pure void test()
{
    __traits(getAttributes, foo);
    __traits(getAttributes, foo)[0];
}

// https://github.com/dlang/dmd/issues/24763
int f()
{
    int[] a;
    return a[0];
}

@(f()) int y;
enum n = __traits(getAttributes, y).length;
