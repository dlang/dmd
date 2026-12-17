// https://github.com/dlang/dmd/issues/23947
/*
TEST_OUTPUT:
---
fail_compilation/ctfe_ptr_call.c(11): Error: cannot call `add` of type `extern(C) int(int a, int b)` through a pointer to `extern(C) int(...)` at compile time
fail_compilation/ctfe_ptr_call.c(12):        called from here: `test()`
fail_compilation/ctfe_ptr_call.c(12):        while evaluating: `static assert(test() == 1)`
---
*/
int add(int a, int b) { return a + b; }
int test(void) { int (*fp)() = add; return fp(1); }
_Static_assert(test() == 1, "");
