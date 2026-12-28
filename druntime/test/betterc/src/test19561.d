/*******************************************/
// https://issues.dlang.org/show_bug.cgi?id=19561

import core.memory;

extern(C) void main() @nogc nothrow pure
{
    int[3] a, b;
    a[] = 0;
    a[] = b[];
    a[] = 1;
    a[] += 1;
    a[] += b[];
    int[3] c = a[] + b[];
}
