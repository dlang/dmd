/*
TEST_OUTPUT:
---
fail_compilation/fail20359.d(14): Error: type `int` is not an expression
fail_compilation/fail20359.d(20): Error: type `int` is not an expression
fail_compilation/fail20359.d(21): Error: type `int` is not an expression
fail_compilation/fail20359.d(21): Error: type `long` is not an expression
fail_compilation/fail20359.d(22): Error: struct `T()` has no type
---
*/

// https://github.com/dlang/dmd/issues/20359

auto f(int i) { return true ? int : i; }
struct T() {}

void test(bool b)
{
    enum ice = f(1);
    auto x = b ? 1 : int;
    auto y = b ? int : long;
    cast(void) (b ? T : 1);
}
