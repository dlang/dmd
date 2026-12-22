/*
TEST_OUTPUT:
---
fail_compilation/lexer5.d(15): Error: number `1e-100f` is not representable as a `float`
fail_compilation/lexer5.d(15):        https://dlang.org/spec/lex.html#floatliteral
fail_compilation/lexer5.d(16): Error: number `1e-10024` is not representable as a `double`
fail_compilation/lexer5.d(16):        `real` literals can be written using the `L` suffix. https://dlang.org/spec/lex.html#floatliteral
fail_compilation/lexer5.d(19): Error: number `1e999` is not representable as a `double`
fail_compilation/lexer5.d(19):        `real` literals can be written using the `L` suffix. https://dlang.org/spec/lex.html#floatliteral
fail_compilation/lexer5.d(20): Error: number `1e99f` is not representable as a `float`
fail_compilation/lexer5.d(20):        https://dlang.org/spec/lex.html#floatliteral
---
*/

static float f = 1e-100f;
static float f2 = 1e-10024;

// https://github.com/dlang/dmd/issues/24757
auto i1 = 1e999i;
auto i2 = 1e99fi;
