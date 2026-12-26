/* TEST_OUTPUT:
---
fail_compilation/failc23_digit_separators.i(15): Error: `0x` isn't a valid integer literal, use `0x0` instead
fail_compilation/failc23_digit_separators.i(15): Error: `=`, `;` or `,` expected to end declaration instead of `'F'`
fail_compilation/failc23_digit_separators.i(16): Error: `0b` isn't a valid integer literal, use `0b0` instead
fail_compilation/failc23_digit_separators.i(16): Error: `=`, `;` or `,` expected to end declaration instead of `'1'`
fail_compilation/failc23_digit_separators.i(17): Error: `=`, `;` or `,` expected to end declaration instead of `2`
fail_compilation/failc23_digit_separators.i(18): Error: binary digit expected, not `2`
fail_compilation/failc23_digit_separators.i(19): Error: `=`, `;` or `,` expected to end declaration instead of `'5'`
fail_compilation/failc23_digit_separators.i(20): Error: missing exponent
fail_compilation/failc23_digit_separators.i(20): Error: `=`, `;` or `,` expected to end declaration instead of `'5'`
---
*/
// https://github.com/dlang/dmd/issues/23225
int a = 0x'F';
int b = 0b'1';
int c = '1'2;
int e = 0b1'2;
double f = 1.'5';
double g = 1e'5';
