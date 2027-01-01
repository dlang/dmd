// https://github.com/dlang/dmd/issues/24779

/*
TEST_OUTPUT:
---
fail_compilation/test24779.d(18): Error: variable `i` cannot be read at compile time
fail_compilation/test24779.d(22): Error: template instance `test24779.main.S!0` error instantiating
fail_compilation/test24779.d(26): Error: variable `j` cannot be read at compile time
---
*/

void main()
{
    template S(int i)
    {
        struct S
        {
            int i = i;
        }
    }

    S!0 whoops;

    struct T
    {
        int j = j;
    }
    T t;
}
