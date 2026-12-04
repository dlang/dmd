// EXTRA_FILES: imports/imp24519minmax.c
// https://github.com/dlang/dmd/pull/24569

/*
TEST_OUTPUT:
---
fail_compilation/diag24519minmax.d(13): Error: enum `imp24519minmax.E24519` is opaque and has no `.min`
---
*/

import imports.imp24519minmax;

enum m = E24519.min;
