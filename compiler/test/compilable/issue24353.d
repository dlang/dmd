// REQUIRED_ARGS: -O

float f(long p1)
{
    float d0 = 1;
    if (d0 > p1)
        d0 *= 0;
    if ((cast(double)d0 * p1) <= cast(real)(d0 <= d0))
        d0 /= (p1 * d0);
    return d0;
}
