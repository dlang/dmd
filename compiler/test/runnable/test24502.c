// https://github.com/dlang/dmd/issues/24502

#include <assert.h>
#include <stdint.h>

char *a[] = { "A", "B" };
uint_least32_t *b[] = { U"X", U"Y", U"", U"Z" }; // same as char32_t; no <uchar.h> on macOS
char *e = "";

int main(void)
{
    assert(a[0][1] == 0);

    assert(b[0][1] == 0);
    assert(b[2] != 0);
    assert(b[2][0] == 0);

    assert(e != 0);
    assert(*e == 0);

    static char *s[] = { "ab", "cd" };
    assert(s[0][2] == 0);

    static struct S { char *p, *q; } g = { "fg", "hj" };
    assert(g.p[2] == 0);

    return 0;
}
