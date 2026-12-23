// https://github.com/dlang/dmd/issues/20875

/*
TEST_OUTPUT:
---
fail_compilation/test20875.d(21): Error: expected 0 arguments, not 1 for non-variadic function type `pure nothrow @nogc @safe void()`
fail_compilation/test20875.d(34): Error: expected 0 arguments, not 1 for non-variadic function type `A1()`
fail_compilation/test20875.d(43): Error: expected 0 arguments, not 1 for non-variadic function type `A2()`
---
*/

struct S
{
    auto front() {}
}

void test()
{
    S res;
    ulong x;
    typeof(res.front)(x);
}

// https://github.com/dlang/dmd/issues/20850
struct A1
{
    this(int a)() {}
}

alias thing1 = A1();

void test20850_1()
{
    thing1(1);
}

enum A2;

alias thing2 = A2();

void test20850_2()
{
    thing2(0);
}
