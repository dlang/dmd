// https://issues.dlang.org/show_bug.cgi?id=12504
void main()
{
    {
        int[0xFF + 1] sta;
        foreach (ubyte i; 0 .. sta.length) {}
        foreach (ubyte i, x; sta) {}
    }
    {
        int[0x7F + 1] sta;
        foreach (byte i; 0 .. sta.length) {}
        foreach (byte i, x; sta) {}
    }
    {
        int[0xFFFF + 1] sta;
        foreach (ushort i; 0 .. sta.length) {}
        foreach (ushort i, x; sta) {}
    }
    {
        int[0x7FFF + 1] sta;
        foreach (short i; 0 .. sta.length) {}
        foreach (short i, x; sta) {}
    }
    {
        immutable int[0xFF + 1] sta;
        static foreach (ubyte i; 0 .. sta.length) {}
        static foreach (ubyte i, x; sta) {}
    }
    {
        immutable int[0x7F + 1] sta;
        static foreach (byte i; 0 .. sta.length) {}
        static foreach (byte i, x; sta) {}
    }
    {
        immutable int[0xFFFF + 1] sta;
        static foreach (ushort i; 0 .. sta.length) {}
    }
    {
        immutable int[0x7FFF + 1] sta;
        static foreach (short i; 0 .. sta.length) {}
    }
}

// https://github.com/dlang/dmd/issues/24102
int count(I, size_t length)()
{
    int[length] sta;
    int n;
    foreach (I i, ref x; sta)
        assert(&x == &sta[n++] && i == n - 1);
    foreach_reverse (I i, ref x; sta)
        assert(&x == &sta[--n] && i == n);
    assert(n == 0);
    foreach (I i, x; sta[0 .. length])
        n++;
    return n;
}

static assert(count!(ubyte, 256) == 256);
static assert(count!(const byte, 128) == 128);
static assert(count!(uint, 0) == 0);
