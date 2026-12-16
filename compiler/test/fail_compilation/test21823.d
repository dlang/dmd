// https://github.com/dlang/dmd/issues/21823
// Can be removed (or moved to compilable/) once https://github.com/dlang/dmd/issues/24665 is fixed.
/*
DISABLED: freebsd32 openbsd32 linux32 osx32 win32 hurd32
TEST_OUTPUT:
---
fail_compilation/test21823.d(14): Error: array cast from `float[4]` to `immutable(float[4])` is not supported at compile time
---
*/

import core.simd;

static immutable float4 x = [1, 2, 3, 4];
static immutable float y = x[0];
