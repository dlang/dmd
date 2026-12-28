/**
TEST_OUTPUT:
---
fail_compilation/issue20627.d(37): Error: `shared static` constructor can only be of D linkage
fail_compilation/issue20627.d(38): Error: `shared static` destructor can only be of D linkage
fail_compilation/issue20627.d(39): Error: `static` constructor can only be of D linkage
fail_compilation/issue20627.d(40): Error: `static` destructor can only be of D linkage
fail_compilation/issue20627.d(54): Error: `shared static` constructor can only be of D linkage
fail_compilation/issue20627.d(55): Error: `shared static` destructor can only be of D linkage
fail_compilation/issue20627.d(56): Error: `static` constructor can only be of D linkage
fail_compilation/issue20627.d(57): Error: `static` destructor can only be of D linkage
fail_compilation/issue20627.d(62): Error: `shared static` constructor can only be of D linkage
fail_compilation/issue20627.d(63): Error: `shared static` destructor can only be of D linkage
fail_compilation/issue20627.d(64): Error: `static` constructor can only be of D linkage
fail_compilation/issue20627.d(65): Error: `static` destructor can only be of D linkage
---
*/

// OK, default linkage
shared static this () {}
shared static ~this () {}
static this () {}
static ~this () {}

// Still okay
extern(D)
{
    shared static this () {}
    shared static ~this () {}
    static this () {}
    static ~this () {}
}

// No!
extern(C)
{
    shared static this () {}
    shared static ~this () {}
    static this () {}
    static ~this () {}
}

// Disabled because platform specific
version (none) extern(Objective-C)
{
    shared static this () {}
    shared static ~this () {}
    static this () {}
    static ~this () {}
}

extern(C++)
{
    shared static this () {}
    shared static ~this () {}
    static this () {}
    static ~this () {}
}

extern(System)
{
    shared static this () {}
    shared static ~this () {}
    static this () {}
    static ~this () {}
}
