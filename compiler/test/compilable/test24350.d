// REQUIRED_ARGS: -O -m64
// https://github.com/dlang/dmd/issues/24350

import core.simd;

int4 f(int4 v) { return 1 ^ (v <= v); }
