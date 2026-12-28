// https://github.com/dlang/dmd/issues/19514
/*
TEST_OUTPUT:
---
fail_compilation/test19514.d(14): Error: string mixin expansion exceeded nesting limit of 500
fail_compilation/test19514.d(15): Error: string mixin expansion exceeded nesting limit of 500
fail_compilation/test19514.d(18): Error: string mixin expansion exceeded nesting limit of 500
fail_compilation/test19514.d(19): Error: string mixin expansion exceeded nesting limit of 500
fail_compilation/test19514.d(22): Error: string mixin expansion exceeded nesting limit of 500
---
*/

enum expr = "mixin(expr)";
enum value = mixin(expr);
alias T = mixin(expr);

enum code = "mixin(code);";
mixin(code);
enum f = () { mixin(code); };

enum interp = q{i"$(mixin(interp))"};
enum x = mixin(interp);
