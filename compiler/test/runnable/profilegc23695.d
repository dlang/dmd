/*
REQUIRED_ARGS: -profile=gc
RUN_OUTPUT:
---
bytes allocated, allocations, type, function, file:line
             48	              1	C profilegc23695.main runnable/profilegc23695.d:28
             16	              1	S profilegc23695.main runnable/profilegc23695.d:29
---
*/
// https://github.com/dlang/dmd/issues/23695

import core.runtime;

class C
{
    ubyte[32] x;
}

struct S
{
    ubyte[16] x;
}

void main()
{
    profilegc_setlogfilename("");

    auto c = new C();
    auto s = new S();
}
