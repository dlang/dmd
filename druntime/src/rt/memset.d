/**
 * Compatibility entry points for objects produced by older compilers.
 *
 * Copyright: Copyright Digital Mars 2004 - 2026
 * License:   $(HTTP www.boost.org/LICENSE_1_0.txt, Boost License 1.0)
 * Authors:   Walter Bright
 * Source: $(DRUNTIMESRC rt/_memset.d)
 */

module rt.memset;

import core.internal.array.filling : _d_arrayfill;

version (D_SIMD) import core.simd : void16;

extern (C):

struct d_cdouble { double re, im; }
struct d_creal { real re, im; }

deprecated("For compatibility with older compilers only"):

short *_memset16(short *p, short value, size_t count)
{
    _d_arrayfill!(typeof(value)[], false)(p[0 .. count], value);
    return p;
}

int *_memset32(int *p, int value, size_t count)
{
    _d_arrayfill!(typeof(value)[], false)(p[0 .. count], value);
    return p;
}

long *_memset64(long *p, long value, size_t count)
{
    _d_arrayfill!(typeof(value)[], false)(p[0 .. count], value);
    return p;
}

d_cdouble *_memset128(d_cdouble *p, d_cdouble value, size_t count)
{
    _d_arrayfill!(typeof(value)[], false)(p[0 .. count], value);
    return p;
}

void[] *_memset128ii(void[] *p, void[] value, size_t count)
{
    _d_arrayfill!(typeof(value)[], false)(p[0 .. count], value);
    return p;
}

real *_memset80(real *p, real value, size_t count)
{
    _d_arrayfill!(typeof(value)[], false)(p[0 .. count], value);
    return p;
}

d_creal *_memset160(d_creal *p, d_creal value, size_t count)
{
    _d_arrayfill!(typeof(value)[], false)(p[0 .. count], value);
    return p;
}

void *_memsetn(void *p, void *value, int count, size_t sizelem)
{
    if (count > 0)
        _d_arrayfill(p, value, count, sizelem);
    return p;
}

float *_memsetFloat(float *p, float value, size_t count)
{
    _d_arrayfill!(typeof(value)[], false)(p[0 .. count], value);
    return p;
}

double *_memsetDouble(double *p, double value, size_t count)
{
    _d_arrayfill!(typeof(value)[], false)(p[0 .. count], value);
    return p;
}

version (D_SIMD)
{
    void16* _memsetSIMD(void16 *p, void16 value, size_t count)
    {
        _d_arrayfill!(typeof(value)[], false)(p[0 .. count], value);
        return p;
    }
}
