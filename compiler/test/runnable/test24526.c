// https://github.com/dlang/dmd/issues/24526

#include <assert.h>

struct A { char *s; };
struct B { int i; struct A inner; };

int main()
{
    struct A a = {""};
    assert(a.s != 0);
    assert(a.s[0] == '\0');

    struct A b = {.s = ""};
    assert(b.s != 0);
    assert(b.s[0] == '\0');

    struct A c;
    c = (struct A){""};
    assert(c.s != 0);
    assert(c.s[0] == '\0');

    struct A d = (struct A){""};
    assert(d.s != 0);
    assert(d.s[0] == '\0');

    struct B e = {0, {""}};
    assert(e.inner.s != 0);
    assert(e.inner.s[0] == '\0');

    return 0;
}
