/*
TEST_OUTPUT:
---
fail_compilation/ctfe_ptr_cast.d(14): Error: reinterpreting cast from `int()*` to `int(int)*` is not supported in CTFE
fail_compilation/ctfe_ptr_cast.d(17): Error: reinterpreting cast from `extern(C) int()*` to `int()*` is not supported in CTFE
fail_compilation/ctfe_ptr_cast.d(21): Error: cannot call `f1` of type `int()` through a pointer to `int(int)` at compile time
fail_compilation/ctfe_ptr_cast.d(22): Error: cannot call `f2` of type `int(int x)` through a pointer to `int()` at compile time
fail_compilation/ctfe_ptr_cast.d(23): Error: cannot call `f2` of type `int(int x)` through a pointer to `int(string)` at compile time
fail_compilation/ctfe_ptr_cast.d(26): Error: cannot call `f3` of type `double()` through a pointer to `int()` at compile time
---
*/

int f1() { return 0; }
auto fp = cast(int function(int)) &f1;

extern(C) int cf() { return 0; }
auto fp2 = cast(int function()) &cf; // target not extern(C)

// https://github.com/dlang/dmd/issues/23947
int f2(int x) { return x; }
int i1 = (cast(int function(int)) &f1)(1);
int i2 = (cast(int function()) &f2)();
int i3 = (cast(int function(string)) &f2)("a");
static assert((cast(int function(int) pure) &f2)(3) == 3); // attributes may differ
double f3() { return 1.5; }
int i4 = (cast(int function()) &f3)();
static assert((cast(int function(int) nothrow) &f4)(3) == 3);
int f4(int x) pure { return x; }
class B { int y = 2; }
class D : B {}
D f5() { return new D; }
static assert((cast(B function()) &f5)().y == 2); // covariant return type
