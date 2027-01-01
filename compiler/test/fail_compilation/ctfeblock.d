/* TEST_OUTPUT:
---
fail_compilation/ctfeblock.d(112): Error: cannot `goto` into `if (__ctfe)` block
fail_compilation/ctfeblock.d(141): Error: cannot jump to `case` inside `if (__ctfe)` block
fail_compilation/ctfeblock.d(148): Error: cannot jump to `default` inside `if (__ctfe)` block
---
*/

/*******************************************/
// https://issues.dlang.org/show_bug.cgi?id=18472
// https://github.com/dlang/dmd/pull/14676

#line 100

struct T { }

@nogc void test1()
{
    int a;
    if (__ctfe)
    {
L1:
        new T();
        a = 3;
    }
    goto L1;
}

@nogc void test2()
{
    if (__ctfe)
    {
        new T();
    }
}

@nogc void test3()
{
    if (!__ctfe)
    {
    }
    else
    {
        int* p = new int;
    }
}

// https://github.com/dlang/dmd/issues/23996
void test4(int x)
{
    switch (x)
    {
        if (__ctfe)
        {
            case 1:
        }
        if (!__ctfe)
        {
        }
        else
        {
            default:
        }
    }
    if (__ctfe)
    {
        switch (x)
        {
            case 1:
            default:
        }
    }
}
