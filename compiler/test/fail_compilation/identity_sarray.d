/*
TEST_OUTPUT:
---
fail_compilation/identity_sarray.d(12): Error: identity comparison of static arrays implicitly coerces them to slices, which are compared by reference
fail_compilation/identity_sarray.d(13): Error: identity comparison of static arrays implicitly coerces them to slices, which are compared by reference
---
*/

void main()
{
    int[2] a, b;
    bool same = a is b;
    bool different = a !is b;
}
