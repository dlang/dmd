// REQUIRED_ARGS: -O -inline

struct Cent
{
    ulong lo;  // low 64 bits
    ulong hi;  // high 64 bits
}

pure bool tst(Cent c)
{
    return c.hi || c.lo;
}

pure Cent dec(Cent c);
pure Cent shl(Cent c, uint n);

pure Cent udivmod(Cent c1, Cent c2, out Cent modulus)
{
    ulong v1 = shl(c2, 3).hi;

    Cent quotient;

    if (tst(quotient))
        quotient = dec(quotient);

    return quotient;
}

/*******************************/
// https://github.com/dlang/dmd/issues/24777

struct Vec3
{
    float x, y, z;
}

float addX(int k, Vec3 v)
{
    foreach (i; 0 .. 1) {} // Leave inlining to the backend.
    return k + v.x;
}

// The inliner must restore the full Vec3 type before copying *p to a temporary.
float test24777a(Vec3* p, int i)
{
    return addX(i * 8, *p);
}

// The backend lowers `*++p` to `(p += 1, *p)`. The right operand also needs the Vec3 type.
float test24777b(ref Vec3* p, int i)
{
    return addX(i * 8, *++p);
}

// Constant folding can expose the comma expression after inlining.
float test24777c(ref Vec3* p, int i)
{
    bool b = true;
    return addX(i * 8, b ? *++p : *p);
}

/*******************************/
// https://github.com/dlang/dmd/issues/24636

void consume(int);

struct S24636
{
    int a, b, c;
}

int f24636(S24636)
{
    while (0) {} // Leave inlining to the backend.
    return 0;
}

void test24636()
{
    // The outer call keeps the optimizer from removing the struct copy.
    consume(f24636(S24636.init));
}
