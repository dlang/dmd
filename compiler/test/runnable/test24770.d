// https://github.com/dlang/dmd/issues/24770
align(64) struct S
{
    int field;
}

__gshared S data = S(1);
__gshared S bss;

void main()
{
    assert((cast(size_t) &data) % 64 == 0);
    assert((cast(size_t) &bss) % 64 == 0);
}
