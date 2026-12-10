// https://github.com/dlang/dmd/issues/24617
#include <assert.h>

int main()
{
    assert(__builtin_types_compatible_p(int, int) == 1);
    assert(__builtin_types_compatible_p(int, const int) == 1);
    assert(__builtin_types_compatible_p(int, short) == 0);
    assert(__builtin_types_compatible_p(int, unsigned int) == 0);
    assert(__builtin_types_compatible_p(int *, int *) == 1);
    assert(__builtin_types_compatible_p(int *, const int *) == 0);
    assert(__builtin_types_compatible_p(void *, void *) == 1);
    return 0;
}
