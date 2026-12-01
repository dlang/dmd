// https://github.com/dlang/dmd/issues/24526

struct A { string s; }
struct B { immutable(char)* s; }
struct C { int i; A inner; }
struct D { string s = ""; }

// Tests the 2.083 regression which is now handled through the same code / fix.
static assert(!__traits(isZeroInit, D));

void main()
{
    A a = A("");
    assert(a.s !is null);
    assert(a.s.length == 0);
    assert(a.s.ptr[0] == '\0');

    A b;
    b = A("");
    assert(b.s !is null);
    assert(b.s.length == 0);
    assert(b.s.ptr[0] == '\0');

    B c = B("");
    assert(c.s !is null);
    assert(c.s[0] == '\0');

    B d;
    d = B("");
    assert(d.s !is null);
    assert(d.s[0] == '\0');

    C e = C(0, A(""));
    assert(e.inner.s !is null);
    assert(e.inner.s.length == 0);
    assert(e.inner.s.ptr[0] == '\0');

    D f;
    assert(f.s !is null);
    assert(f.s.length == 0);
    assert(f.s.ptr[0] == '\0');
}
