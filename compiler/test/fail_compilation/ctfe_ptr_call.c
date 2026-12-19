// https://github.com/dlang/dmd/issues/23947
/*
TEST_OUTPUT:
---
fail_compilation/ctfe_ptr_call.c(14): Error: cannot call `add` of type `extern(C) int(int a, int b)` through a pointer to `extern(C) int(...)` at compile time
fail_compilation/ctfe_ptr_call.c(15):        called from here: `test()`
fail_compilation/ctfe_ptr_call.c(15):        while evaluating: `static assert(test() == 1)`
fail_compilation/ctfe_ptr_call.c(18): Error: cannot call `half` of type `extern(C) double()` through a pointer to `extern(C) int()` at compile time
fail_compilation/ctfe_ptr_call.c(19):        called from here: `test2()`
fail_compilation/ctfe_ptr_call.c(19):        while evaluating: `static assert(test2() == 0)`
---
*/
int add(int a, int b) { return a + b; }
int test(void) { int (*fp)() = add; return fp(1); }
_Static_assert(test() == 1, "");

double half(void) { return 0.5; }
int test2(void) { return ((int (*)(void)) half)(); }
_Static_assert(test2() == 0, "");
