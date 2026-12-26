// https://github.com/dlang/dmd/issues/23225
// Not a .c file because a C11 preprocessor doesn't know digit separators

// C23 6.4.4.2
_Static_assert(1'000'000 == 1000000, "decimal");
_Static_assert(1'0u == 10u, "suffix");
_Static_assert(0'10 == 8, "octal");
_Static_assert(01'7 == 15, "octal");
_Static_assert(0x1'2'3'4 == 0x1234, "hexadecimal");
_Static_assert(0xF'f'eULL == 0xFFE, "hexadecimal");
_Static_assert(0b11'10'11'01 == 0xED, "binary");
_Static_assert('1' == 49, "character constant");

// C23 6.4.4.3
_Static_assert(3.141'592 == 3.141592, "fraction");
_Static_assert(1'0.5 == 10.5, "integer part");
_Static_assert(0'9.5 == 9.5, "leading zero");
_Static_assert(.2'5f == .25f, "no integer part");
_Static_assert(1e1'0 == 1e10, "exponent");
_Static_assert(0x1'0.8'0p1'0 == 16896.0, "hexadecimal");
