/*
TEST_OUTPUT:
---
fail_compilation/fail24387.d(10): Error: cannot make expression out of initializer for `a`
fail_compilation/fail24387.d(11): Error: template instance `fail24387.a!int` error instantiating
---
*/

// https://github.com/dlang/dmd/issues/24387
enum int[] a(T) = [a!T[0]];
enum x = a!int;
