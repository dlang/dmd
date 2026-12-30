/*
TEST_OUTPUT:
---
fail_compilation/fail19533.d(14): Error: cannot modify `const` expression `*(c ? b : cast(const(Base)*)d)`
---
*/
// https://github.com/dlang/dmd/issues/19533

class Base {}
class Derived : Base {}

void test(bool c, Base* b, Derived* d)
{
    *(c ? b : d) = new Base;
}
