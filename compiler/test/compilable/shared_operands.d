/* REQUIRED_ARGS: -preview=nosharedaccess
PERMUTE_ARGS: -checkaction=context
*/

// The result of arithmetic is an rvalue, even if its type is `shared`
shared(int) getInt();

void arithmetic(int[] arr)
{
    int a = getInt() + getInt();
    int b = -getInt() + 1;
    int c = (getInt() << 1) * 2;
    int d = arr[getInt() + getInt()];
    if (getInt() & getInt()) {}
    if (~getInt() > 0) {}
    switch (getInt() ^ getInt()) { default: }
}

class K
{
    shared int v;
    this() shared
    {
        if (v + 1 > 0) {}
        int q = v * v;
        int r = -v;
    }
}

synchronized class Sync
{
    private int k;
    void f()
    {
        if (k > 0) {}
        k = k + 1;
        int q = k * k;
        int r = ~k + (k << 1);
    }
}

class C {}
shared(C) getC();

// These are stored in temporaries of the compiler
void temporaries(shared(int)[] arr, C c)
{
    arr ~= 1;
    assert(getC() == c); // with `-checkaction=context`
}
