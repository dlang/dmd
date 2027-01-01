// https://issues.dlang.org/show_bug.cgi?id=19946

import core.stdc.stdio;

template Tests(TY)
{
    void test1()
    {
	TY[24] ba;
	ba[0..23] = 0x40;
	check1(ba[]);
    }

    void check1(TY[] ba)
    {
	foreach (i; 0 .. 23)
	{
	    //printf("ba[%d] = 0x%02x\n", i, ba[i]);
	    assert(ba[i] == 0x40);
	}
	assert(ba[23] == 0);
    }
}

// https://github.com/dlang/dmd/issues/19579
pragma(inline, false)
void fillRows(uint* p, size_t rows, uint start)
{
    foreach (i; 0 .. rows)
        (p + 4 * i)[0 .. 4] = cast(uint)(start + i);
}

void testFillBounds()
{
    int[8] a;
    int i, calls;
    int bound() { return ++i; }
    int value() { return ++calls; }

    auto slice = a[bound() .. bound() + 2] = value();
    assert(i == 2 && calls == 1);
    assert(slice.ptr == &a[1] && slice.length == 3);
    assert(a[3] == 1 && a[4] == 0);
    a[2 .. 2] = value();
    assert(calls == 2);

    size_t lo = 2;
    a[lo .. cast(ubyte)(lo + 257)] = 3;
    assert(a[2] == 3 && a[3] == 1);

    auto cleared = a[1 .. 3] = 0;
    assert(cleared.ptr == &a[1] && cleared.length == 2);
    assert(cleared[0] == 0 && cleared[1] == 0 && a[3] == 1);

    pragma(inline, false)
    static ushort[] fill(ushort[] dst) { return dst[] = 0xabcd; }

    foreach (n; 0 .. 18)
    {
        ushort[19] data;
        auto result = fill(data[1 .. n + 1]);
        assert(result.ptr == &data[1] && result.length == n);
        foreach (x; result)
            assert(x == 0xabcd);
        assert(data[0] == 0 && data[n + 1] == 0);
    }

    uint[12] rows = void;
    fillRows(rows.ptr, 3, 42);
    foreach (j, x; rows)
        assert(x == 42 + j / 4);

    size_t[4] addresses;
    addresses[] = cast(size_t) &addresses;
    foreach (address; addresses)
        assert(address == cast(size_t) &addresses);
}

int main()
{
    testFillBounds();
    Tests!byte.test1();
    Tests!short.test1();
    Tests!int.test1();
    Tests!long.test1();

    Tests!ubyte.test1();
    Tests!ushort.test1();
    Tests!uint.test1();
    Tests!ulong.test1();
    return 0;
}
