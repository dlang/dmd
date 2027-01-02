/*
REQUIRED_ARGS: -O
*/

// Verify unsigned 32/64-bit multiplication by large constants and register
// operands computes exact low-N-bit wraparound results, including when the
// RHS contains a function call or the result feeds condition flags.

pragma(inline, false) ulong mulConst64(ulong x) nothrow @nogc
{
    return x * 0xAAAA_AAAA_AAAA_AAABUL;
}

pragma(inline, false) ulong mulPair64(ulong a, ulong b) nothrow @nogc
{
    return (a ^ 0x5555_5555_5555_5555UL) * (b + 0x9E37_79B9_7F4A_7C15UL);
}

pragma(inline, false) uint mulPair32(uint a, uint b) nothrow @nogc
{
    return (a ^ 0x1234_5678u) * (b + 0x9E37_79B9u);
}

pragma(inline, false) ulong rhsCall(ulong b) nothrow @nogc
{
    return (b << 1) ^ 0x0123_4567_89AB_CDEFUL;
}

pragma(inline, false) ulong mulWithCall(ulong a, ulong b) nothrow @nogc
{
    return (a + 3UL) * rhsCall(b);
}

pragma(inline, false) bool mulTestZero(ulong a, ulong b) nothrow @nogc
{
    return (a * b) == 0;
}

pragma(inline, false) bool isDiv12_u64_ref(ulong x) nothrow @nogc
{
    // Mirrors the exact divisibility pattern (mul by large 64-bit constant + ror + cmp)
    ulong y = x * 0xAAAA_AAAA_AAAA_AAABUL;
    y = (y >> 2) | (y << 62);
    return y <= 0x1555_5555_5555_5555UL;
}

void main()
{
    assert(mulConst64(0) == 0);
    assert(mulConst64(3) == 1);
    assert(mulConst64(ulong.max) == 0x5555_5555_5555_5555UL);
    assert(mulPair64(0x5555_5555_5555_5555UL, 0) == 0);
    // 0x5555_5555_5555_5554 ^ 0x5555_5555_5555_5555 == 1
    assert(mulPair64(0x5555_5555_5555_5554UL, 1) == 0x9E37_79B9_7F4A_7C16UL);
    // 0x5555_5555_5555_5556 ^ 0x5555_5555_5555_5555 == 3
    assert(mulPair64(0x5555_5555_5555_5556UL, 1) == 0xDAA6_6D2C_7DDF_7442UL);
    assert(mulPair32(0x1234_5679u, 1) == 0x9E37_79BAu);
    assert(mulWithCall(2, 0) == 5UL * 0x0123_4567_89AB_CDEFUL);
    assert(mulTestZero(0, 7));
    assert(!mulTestZero(3, 7));
    assert(mulTestZero(1UL << 32, 1UL << 32));
    assert(isDiv12_u64_ref(0));
    assert(isDiv12_u64_ref(12));
    assert(!isDiv12_u64_ref(13));
    assert(isDiv12_u64_ref((ulong.max / 12) * 12));
    assert(!isDiv12_u64_ref((ulong.max / 12) * 12 + 1));

    // Exercise CF/OF flag-sensitive multiply paths (core.checkedint)
    import core.checkedint : mulu, muls;
    bool ovf = false;
    assert(mulu(ulong(1) << 32, ulong(1) << 32, ovf) == 0 && ovf);
    ovf = false;
    assert(mulu(6UL, 7UL, ovf) == 42UL && !ovf);
    ovf = false;
    assert(muls(long.max, 2L, ovf) == -2L && ovf);
    ovf = false;
    assert(muls(-6L, 7L, ovf) == -42L && !ovf);
}
