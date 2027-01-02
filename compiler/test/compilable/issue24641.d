// REQUIRED_ARGS: -O -m32 -os=linux

// ICE with -m32 -O on struct literal
// http://github.com/dlang/dmd/issue/24641

struct S { uint a, b; }
S f()
{
    uint v;
    S s = S(v, v & 31);
    return s;
}
