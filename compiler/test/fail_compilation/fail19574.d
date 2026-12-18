/*
TEST_OUTPUT:
---
fail_compilation/fail19574.d(18): Deprecation: use of imaginary type `ifloat` is deprecated, use `float` instead
fail_compilation/fail19574.d(18): Deprecation: use of imaginary type `ifloat` is deprecated, use `float` instead
fail_compilation/fail19574.d(21): Deprecation: use of imaginary type `ifloat` is deprecated, use `float` instead
fail_compilation/fail19574.d(18): Deprecation: use of complex type `cfloat` is deprecated, use `std.complex.Complex!(float)` instead
fail_compilation/fail19574.d(18): Error: cannot convert `&ifloat` to `uint*` at compile time
fail_compilation/fail19574.d(20):        called from here: `paint(1.0Fi)`
fail_compilation/fail19574.d(18): Error: cannot convert `&uint` to `ifloat*` at compile time
fail_compilation/fail19574.d(21):        called from here: `paint(1u)`
fail_compilation/fail19574.d(18): Error: cannot convert `&cfloat` to `ulong*` at compile time
fail_compilation/fail19574.d(22):        called from here: `paint((1.0F+1.0Fi))`
---
*/
// https://github.com/dlang/dmd/issues/19574

U paint(U, T)(T value) { return *cast(U*) &value; }

enum a = paint!uint(1.0fi);
enum b = paint!ifloat(1u);
enum c = paint!ulong(1.0f + 1.0fi);
