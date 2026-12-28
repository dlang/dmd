/*
TEST_OUTPUT:
---
fail_compilation/nestedtempl3.d(26): Error: cannot access frame pointer of `nestedtempl3.test.S!(i)`
fail_compilation/nestedtempl3.d(36): Error: delegate `nestedtempl3.testNestedCapture.LocalS.__lambda_L36_C18` cannot access variable `local` in frame of function `nestedtempl3.testNestedCapture`
fail_compilation/nestedtempl3.d(31):        `local` declared here
fail_compilation/nestedtempl3.d(37): Error: cannot access frame pointer of `nestedtempl3.testNestedCapture.Other`
---
*/

void test()
{
    int i;

    auto f0()
    {
        int j = 10;
        struct S(alias a)
        {
            auto get() { return j; }
        }
        return S!i();
    }

    alias S = typeof(f0());
    auto s = S();
}

void testNestedCapture()
{
    int local;
    struct Other { void bar() { local = 1; } }
    struct LocalS
    {
        void bar() { local = 1; }
        auto f = { return local; };
        auto g = { Other o; };
    }
}
