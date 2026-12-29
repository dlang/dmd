// https://github.com/dlang/dmd/issues/20045
void test20045(int i)
{
    switch (i)
    {
        while (i > 0)
            case 1: --i;
        goto default;
        default: break;
    }

    switch (i)
    {
        while (true)
        {
            case 1:
                if (--i == 0)
                    goto default;
        }
        default: break;
    }
}
