/*
TEST_OUTPUT:
---
fail_compilation/parse19277.d(12): Error: storage class `ref` has no effect in type aliases
fail_compilation/parse19277.d(13): Error: storage class `__gshared` has no effect in type aliases
fail_compilation/parse19277.d(14): Error: storage class `static` has no effect in type aliases
fail_compilation/parse19277.d(15): Error: storage class `extern` has no effect in type aliases
fail_compilation/parse19277.d(16): Error: storage class `scope` has no effect in type aliases
---
*/

alias T = ref int;
alias U = __gshared int;
alias V = static int;
alias W = extern int;
alias Dg = scope void delegate();

alias F = ref pure nothrow @nogc @safe @live int function();
alias G = ref pure nothrow @nogc @system @live int delegate();
