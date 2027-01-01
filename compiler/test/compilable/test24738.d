// REQUIRED_ARGS: -m64 -os=windows -mcpu=avx
// https://github.com/dlang/dmd/issues/24738

alias V = __vector(void[32]);

V getVector();

V forwardVector()
{
    return getVector();
}
