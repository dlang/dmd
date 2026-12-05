// https://github.com/dlang/dmd/issues/24443

float f = 0b1f;
static assert(is(typeof(0b1f) == float));
static assert(0b101F == 5.0f);
static assert(0b1_0000f == 16.0f);
