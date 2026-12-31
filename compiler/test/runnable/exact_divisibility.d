/*
REQUIRED_ARGS: -O
*/

// Test Granlund-Montgomery exact unsigned divisibility rewrite:
//   (u % C) == 0  /  (u % C) != 0  /  (u % C) <= 0  /  (u % C) > 0

pragma(inline, false) bool isDiv3_u32(uint x) nothrow @nogc { return (x % 3) == 0; }
pragma(inline, false) bool isDiv7_u32(uint x) nothrow @nogc { return (x % 7) == 0; }
pragma(inline, false) bool notDiv10_u32(uint x) nothrow @nogc { return (x % 10) != 0; }
pragma(inline, false) bool isDiv12_u32(uint x) nothrow @nogc { return (x % 12) == 0; }
pragma(inline, false) bool isDiv15_le_u32(uint x) nothrow @nogc { return (x % 15) <= 0; }
pragma(inline, false) bool notDiv17_gt_u32(uint x) nothrow @nogc { return (x % 17) > 0; }
pragma(inline, false) bool isDivMax_u32(uint x) nothrow @nogc { return (x % uint.max) == 0; }

pragma(inline, false) bool isDiv3_u64(ulong x) nothrow @nogc { return (x % 3) == 0; }
pragma(inline, false) bool isDiv7_u64(ulong x) nothrow @nogc { return (x % 7) == 0; }
pragma(inline, false) bool notDiv10_u64(ulong x) nothrow @nogc { return (x % 10) != 0; }
pragma(inline, false) bool isDiv12_u64(ulong x) nothrow @nogc { return (x % 12) == 0; }
pragma(inline, false) bool isDiv100_le_u64(ulong x) nothrow @nogc { return (x % 100) <= 0; }
pragma(inline, false) bool notDiv14007_gt_u64(ulong x) nothrow @nogc { return (x % 14_007) > 0; }
pragma(inline, false) bool isDivMax_u64(ulong x) nothrow @nogc { return (x % ulong.max) == 0; }

// Runtime-divisor reference to prevent constant folding.
pragma(inline, false) bool refMod32(uint x, uint d) nothrow @nogc { return (x % d) == 0; }
pragma(inline, false) bool refMod64(ulong x, ulong d) nothrow @nogc { return (x % d) == 0; }

// Mixed-sign & non-zero RHS regression guards (must NOT mis-optimize).
pragma(inline, false) bool mixedIntModU32(int x) nothrow @nogc { return (x % 7u) == 0; }
pragma(inline, false) bool signedMod7(int x) nothrow @nogc { return (x % 7) == 0; }
pragma(inline, false) bool remEq1(uint x) nothrow @nogc { return (x % 7u) == 1; }
pragma(inline, false) bool remLe1(uint x) nothrow @nogc { return (x % 7u) <= 1; }
pragma(inline, false) bool remGt1(uint x) nothrow @nogc { return (x % 7u) > 1; }

// Ensure operand with side effects is evaluated exactly once.
__gshared uint gCalls = 0;
pragma(inline, false) uint bump(uint x) nothrow @nogc { ++gCalls; return x; }
pragma(inline, false) ulong bump64(ulong x) nothrow @nogc { ++gCalls; return x; }

void main()
{
    uint[10] e32 = [0, 1, 2, 3, 6, 7, 10, 12, 0x7FFF_FFFFu, uint.max];
    foreach (x; e32)
    {
        assert(isDiv3_u32(x) == refMod32(x, 3));
        assert(isDiv7_u32(x) == refMod32(x, 7));
        assert(notDiv10_u32(x) == !refMod32(x, 10));
        assert(isDiv12_u32(x) == refMod32(x, 12));
        assert(isDiv15_le_u32(x) == refMod32(x, 15));
        assert(notDiv17_gt_u32(x) == !refMod32(x, 17));
        assert(isDivMax_u32(x) == refMod32(x, uint.max));
        assert(remEq1(x) == ((x % 7u) == 1));
        assert(remLe1(x) == ((x % 7u) <= 1));
        assert(remGt1(x) == ((x % 7u) > 1));
    }

    ulong[10] e64 = [0, 1, 2, 3, 7, 10, 12, 100, 0x7FFF_FFFF_FFFF_FFFFUL, ulong.max];
    foreach (x; e64)
    {
        assert(isDiv3_u64(x) == refMod64(x, 3));
        assert(isDiv7_u64(x) == refMod64(x, 7));
        assert(notDiv10_u64(x) == !refMod64(x, 10));
        assert(isDiv12_u64(x) == refMod64(x, 12));
        assert(isDiv100_le_u64(x) == refMod64(x, 100));
        assert(notDiv14007_gt_u64(x) == !refMod64(x, 14_007));
        assert(isDivMax_u64(x) == refMod64(x, ulong.max));
    }

    // Negative signed inputs: verify mixed-sign (int % uint) and signed (int % int) stay exact.
    foreach (int sx; [-14, -7, -6, -1, 0, 1, 6, 7, 14])
    {
        assert(mixedIntModU32(sx) == ((cast(uint) sx) % 7u == 0));
        assert(signedMod7(sx) == ((sx % 7) == 0));
    }

    ulong s = 0x9E3779B97F4A7C15UL;
    ulong next() { s ^= s << 13; s ^= s >> 7; s ^= s << 17; return s; }
    foreach (_; 0 .. 20_000)
    {
        ulong r = next();
        uint u = cast(uint) r;
        assert(isDiv3_u32(u) == refMod32(u, 3));
        assert(isDiv7_u32(u) == refMod32(u, 7));
        assert(notDiv10_u32(u) == !refMod32(u, 10));
        assert(isDiv12_u32(u) == refMod32(u, 12));
        assert(isDiv15_le_u32(u) == refMod32(u, 15));
        assert(notDiv17_gt_u32(u) == !refMod32(u, 17));

        assert(isDiv3_u64(r) == refMod64(r, 3));
        assert(isDiv7_u64(r) == refMod64(r, 7));
        assert(notDiv10_u64(r) == !refMod64(r, 10));
        assert(isDiv12_u64(r) == refMod64(r, 12));
        assert(isDiv100_le_u64(r) == refMod64(r, 100));
        assert(notDiv14007_gt_u64(r) == !refMod64(r, 14_007));
    }

    gCalls = 0;
    assert((bump(14) % 7u) == 0 && gCalls == 1);
    assert((bump(15) % 7u) != 0 && gCalls == 2);
    assert((bump(24) % 12u) == 0 && gCalls == 3);
    assert((bump(25) % 14u) != 0 && gCalls == 4);
    assert((bump64(120) % 12UL) == 0 && gCalls == 5);
    assert((bump64(121) % 12UL) != 0 && gCalls == 6);

    // Check max-multiple boundaries (both uint.max and ulong.max are divisible by 3).
    assert(isDiv3_u32(uint.max));
    assert(!isDiv3_u32(uint.max - 1));
    assert(isDiv3_u64((ulong.max / 3) * 3));
    assert(!isDiv3_u64((ulong.max / 3) * 3 - 1));
    assert(isDiv7_u64((ulong.max / 7) * 7));
    assert(!isDiv7_u64((ulong.max / 7) * 7 + 1));
}
