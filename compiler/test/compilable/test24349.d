// REQUIRED_ARGS: -O -m64
// https://github.com/dlang/dmd/issues/24349

import core.simd;

ushort8 f(ushort8 p) { return 0 - (p * 1); }
