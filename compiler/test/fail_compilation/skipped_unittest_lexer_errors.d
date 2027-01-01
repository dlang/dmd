/*
TEST_OUTPUT:
---
fail_compilation/skipped_unittest_lexer_errors.d(13): Error: character 0x20ac is not allowed as a continue character in an identifier
fail_compilation/skipped_unittest_lexer_errors.d(16): Error: closing `}` of unittest not found before end of file
---
*/

// Lexical errors and `__EOF__` inside skipped unittest bodies

unittest
{
    auto b€c = 1;
}

unittest
{
    __EOF__
}
