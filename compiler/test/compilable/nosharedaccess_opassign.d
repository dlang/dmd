// REQUIRED_ARGS: -preview=nosharedaccess

// Assigning to a struct or class with a shared `opAssign` is a method call,
// not a direct access to the left-hand side.

struct S
{
    int value;
    void opAssign(int) shared {}
}

struct T
{
    void opAssign(X)(X) shared {}
}

class C
{
    void opAssign(int) shared {}
}

struct Outer
{
    shared S s;
    S[2] array;

    void unsharedMethod() { s = 1; }
    void sharedMethod() shared { s = 1; array[0] = 1; }
}

shared S gs;
shared T gt;
shared C gc;

void test(ref shared S rs, shared(S)* ps, shared(S)[] slice)
{
    gs = 1;
    gt = 1;
    gc = 1;
    rs = 1;
    *ps = 1;
    slice[0] = 1;
}
