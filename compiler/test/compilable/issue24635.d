// https://github.com/dlang/dmd/issues/24635

short f(short x, int n) { x >>>= n; return x; }
byte g(byte x, int n) { x >>>= n; return x; }
ushort h(ushort x, int n) { x >>>= n; return x; }

static assert(f(-1, 1) == 32767);
static assert(g(-1, 1) == 127);
static assert(h(0xFFFF, 1) == 32767);
