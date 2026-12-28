// https://github.com/dlang/dmd/issues/24808

struct S
{
    ~this() {}
}

class C
{
    this(S, int[]) {}
}

int mayThrow();

void test()
{
    new C(S(), [mayThrow()]);
}
