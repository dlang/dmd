// REQUIRED_ARGS: -m64
// https://github.com/dlang/dmd/issues/24348

import core.simd;

float4 f(float4 v) { return cast(float4)(cast(float4)(0 >= v) > v); }
