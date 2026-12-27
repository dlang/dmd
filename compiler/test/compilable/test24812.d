// https://github.com/dlang/dmd/issues/24812

struct S { int a; }

int f()
{
    S[1] x = [S(1)], y;
    y = x;
    y[0].a = 5;
    return x[0].a;
}
static assert(f() == 1);

int nested()
{
    S[1][1] x = [[S(1)]], y;
    y = x;
    y[0][0].a = 5;
    return x[0][0].a;
}
static assert(nested() == 1);

struct P { int n; this(this) { ++n; } }

int postblit()
{
    P[1] x, y;
    y = x;
    return x[0].n * 10 + y[0].n;
}
static assert(postblit() == 1);
