// https://github.com/dlang/dmd/issues/19514
/*
TEST_OUTPUT:
---
fail_compilation/test19514.d(13): Error: string mixin expansion exceeded nesting limit of 500
fail_compilation/test19514.d(14): Error: string mixin expansion exceeded nesting limit of 500
fail_compilation/test19514.d(17): Error: string mixin expansion exceeded nesting limit of 500
fail_compilation/test19514.d(18): Error: string mixin expansion exceeded nesting limit of 500
---
*/

enum expr = "mixin(expr)";
enum value = mixin(expr);
alias T = mixin(expr);

enum code = "mixin(code);";
mixin(code);
enum f = () { mixin(code); };
