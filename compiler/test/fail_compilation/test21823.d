// https://github.com/dlang/dmd/issues/21823
// Can be removed (or moved to compilable/) once vector CTFE ops (#24665, #24666) are implemented.
/*
DISABLED: freebsd32 openbsd32 linux32 osx32 win32 hurd32
TEST_OUTPUT:
---
fail_compilation/test21823.d(16): Error: array cast from `float[4]` to `immutable(float[4])` is not supported at compile time
fail_compilation/test21823.d(15): Error: CTFE internal error: non-constant value `cast(immutable(__vector(float[4])))[1.0F, 2.0F, 3.0F, 4.0F]`
fail_compilation/test21823.d(17): Error: `x + x` cannot be interpreted at compile time
---
*/

import core.simd;

static immutable float4 x = [1, 2, 3, 4];
static immutable float y = x[0];
static immutable float4 z = x + x;
