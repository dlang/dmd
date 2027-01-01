
/**************************************
 * Tests aimed at the Arm code generator, even though they also
 * need to pass the x86 compiler.
 */

pragma(inline, false)
{
ulong movregconst64_0()  { return 0x123456789abcdef0; }
ulong movregconst64_1()  { return 0x12345678; }
ulong movregconst64_2()  { return 0xFFFF5678; }
ulong movregconst64_3()  { return 0x1234FFFF; }
ulong movregconst64_4()  { return 0xFFFF_FFFF_FFFF_1234; }
ulong movregconst64_5()  { return 0xFFFF_FFFF_1234_FFFF; }
ulong movregconst64_6()  { return 0xFFFF_1234_FFFF_FFFF; }
ulong movregconst64_7()  { return 0x1234_FFFF_FFFF_FFFF; }
ulong movregconst64_8()  { return 0x5555_5555_5555_5555; }
ulong movregconst64_9()  { return 0xAAAA_AAAA_AAAA_AAAA; }
ulong movregconst64_10() { return 0xFFFF_FFFF_FFFF_FFFE; }

uint movregconst32_0() { return 0x12345678; }
uint movregconst32_1() { return 0xFFFF5678; }
uint movregconst32_2() { return 0x1234FFFF; }
uint movregconst32_3() { return 0x55555555; }
uint movregconst32_4() { return 0xAAAAAAAA; }
uint movregconst32_5() { return 0xFFFFFFFF; }
}

// Returns nonzero if any value is wrong
int testmovregconst()
{
    int r;
    r |= movregconst64_0()  != 0x123456789abcdef0;
    r |= movregconst64_1()  != 0x12345678;
    r |= movregconst64_2()  != 0xFFFF5678;
    r |= movregconst64_3()  != 0x1234FFFF;
    r |= movregconst64_4()  != 0xFFFF_FFFF_FFFF_1234;
    r |= movregconst64_5()  != 0xFFFF_FFFF_1234_FFFF;
    r |= movregconst64_6()  != 0xFFFF_1234_FFFF_FFFF;
    r |= movregconst64_7()  != 0x1234_FFFF_FFFF_FFFF;
    r |= movregconst64_8()  != 0x5555_5555_5555_5555;
    r |= movregconst64_9()  != 0xAAAA_AAAA_AAAA_AAAA;
    r |= movregconst64_10() != 0xFFFF_FFFF_FFFF_FFFE;
    r |= movregconst32_0()  != 0x12345678;
    r |= movregconst32_1()  != 0xFFFF5678;
    r |= movregconst32_2()  != 0x1234FFFF;
    r |= movregconst32_3()  != 0x55555555;
    r |= movregconst32_4()  != 0xAAAAAAAA;
    r |= movregconst32_5()  != 0xFFFFFFFF;
    return r;
}

/******************************************************/

int testFrameOffset()
{
    static struct Frame
    {
        align(1):
        ubyte[257] padding;
        uint value;
    }

    pragma(inline, false)
    static uint exchange(ref Frame frame)
    {
        const old = frame.value;
        frame.value = 42;
        return old;
    }

    Frame frame = void;
    frame.value = 0x12345678;
    return exchange(frame) != 0x12345678 || frame.value != 42;
}

// https://github.com/dlang/dmd/issues/19579
pragma(inline, false)
void fill(T)(T[] dst, T value)
{
    dst[] = value;
}

int testFill()
{
    ushort[4] small = [1, 2, 3, 4];
    fill!ushort(small[1 .. 3], 0xabcd);
    if (small[1] != 0xabcd || small[2] != 0xabcd || small[3] != 4)
        return 1;

    ulong[4] wide = [1, 2, 3, 4];
    fill(wide[1 .. 3], 0x1234_5678_9abc_def0UL);
    if (wide[1] != 0x1234_5678_9abc_def0UL || wide[2] != wide[1] || wide[3] != 4)
        return 2;

    real[2] a = void;
    fill(a[], 1.25L);
    if (a[0] !is 1.25L || a[1] !is 1.25L)
        return 3;

    float[4] f;
    if (f[0] !is float.init)
        return 4;
    f[] = -0.0f;
    if (f[3] !is -0.0f)
        return 5;
    return 0;
}

extern(C) int main()
{
    return testmovregconst() | testFrameOffset() | testFill();
}
