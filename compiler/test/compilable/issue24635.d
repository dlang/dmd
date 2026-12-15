// https://github.com/dlang/dmd/issues/24635

short ushr_s(short x, int n) { x >>>= n; return x; }
byte ushr_b(byte x, int n) { x >>>= n; return x; }
ushort ushr_u(ushort x, int n) { x >>>= n; return x; }

short shr_s(short x, int n) { x >>= n; return x; }
short shl_s(short x, int n) { x <<= n; return x; }
byte shl_b(byte x, int n) { x <<= n; return x; }

static assert(ushr_s(-1, 1) == 32767);
static assert(ushr_b(-1, 1) == 127);
static assert(ushr_u(0xFFFF, 1) == 32767);

static assert(shr_s(-4, 1) == -2);
static assert(shl_s(0x4000, 1) == short.min);
static assert(shl_b(1, 10) == 0);
