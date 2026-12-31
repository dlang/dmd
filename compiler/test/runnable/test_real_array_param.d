void fn(int* x, real[1] arr)
{
    auto y = *x;  // should not segfault
    assert(y == 42, "x parameter corrupted");
    assert(arr[0] == 1.0, "arr (real[1]) corrupted");
}

// https://github.com/dlang/dmd/issues/24118
double zero() { return 0; }
void fnDouble(double[1] arr) { assert(arr[0] == 1.0); }
void fnFloat(float[1] arr) { assert(arr[0] == 1.0f); }

void test24118()
{
    double[1] d = 1.0;
    float[1] f = 1.0f;
    zero(); // clears XMM0
    fnDouble(d);
    zero();
    fnFloat(f);
}

void main()
{
    test24118();

    real[1] arr = [1.0];
    int x = 42;
    fn(&x, arr);

    assert(x == 42, "x value corrupted");
    assert(arr[0] == 1.0, "arr (real[1]) value corrupted");
}
