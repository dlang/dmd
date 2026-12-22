// REQUIRED_ARGS: -m64 -mcpu=avx
// https://github.com/dlang/dmd/issues/24738

alias V = __vector(void[32]);
alias U = __vector(ubyte[32]);

V getVector()
{
    U u;
    static foreach (i; 0 .. 32)
        u[i] = i;
    return u;
}

V forwardVector()
{
    return getVector();
}

void main()
{
    V v1 = forwardVector();
    U v2 = cast(U)v1;
    static foreach (i; 0 .. 32)
        assert(v2[i] == i);
}
