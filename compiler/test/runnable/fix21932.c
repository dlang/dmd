// https://github.com/dlang/dmd/issues/21932
#include <assert.h>
#include <limits.h>
#include <stdbool.h>

int main()
{
    unsigned ur;
    long unsigned ulr;

    // unsigned overflow must be detected as unsigned, not sign-reinterpreted
    // as a smaller signed value that happens to fit.
    assert(__builtin_add_overflow(UINT_MAX, 1u, &ur) == true);
    assert(__builtin_mul_overflow(UINT_MAX, 2u, &ur) == true);
    assert(__builtin_uadd_overflow(UINT_MAX, 1u, &ur) == true);
    assert(__builtin_umul_overflow(UINT_MAX, 2u, &ur) == true);
    assert(__builtin_sub_overflow(0u, 1u, &ur) == true);
    assert(__builtin_usub_overflow(0u, 1u, &ur) == true);

    assert(__builtin_add_overflow(ULONG_MAX, 1UL, &ulr) == true);
    assert(__builtin_mul_overflow(ULONG_MAX, 2UL, &ulr) == true);

    // non-overflowing cases still compute the right value
    assert(__builtin_add_overflow(10u, 20u, &ur) == false && ur == 30u);
    assert(__builtin_mul_overflow(6u, 7u, &ur) == false && ur == 42u);
    assert(__builtin_sub_overflow(20u, 10u, &ur) == false && ur == 10u);

    // signed overflow checks are unaffected
    int ir;
    assert(__builtin_add_overflow(INT_MAX, 1, &ir) == true);
    assert(__builtin_sadd_overflow(INT_MAX, 1, &ir) == true);
    assert(__builtin_add_overflow(1, 1, &ir) == false && ir == 2);

    // __builtin_clz: leading-zero count
    assert(__builtin_clz(1u) == 31);
    assert(__builtin_clz(0x80000000u) == 0);
    assert(__builtin_clz(0xFFu) == 24);

    return 0;
}
