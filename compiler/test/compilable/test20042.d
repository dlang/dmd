// https://github.com/dlang/dmd/issues/20042

mixin template mix(alias fun)
{
    auto foo(int n)
    {
        return fun(n);
    }
}

void main()
{
    mixin mix!((int n) {
        alias self = __traits(parent, {});
        if (n < 2)
            return n;
        return self(n - 1) + self(n - 2);
    });

    foo(1);
}

alias even = function bool(int n) { return n == 0 || odd(n - 1); };
alias odd = function bool(int n) { return n != 0 && even(n - 1); };

void test()
{
    mixin mix!even;
    foo(1);
}
