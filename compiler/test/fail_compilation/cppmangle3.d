/*
DISABLED: win
TEST_OUTPUT:
---
fail_compilation/cppmangle3.d(15): Error: internal compiler error: type `Alias20047!T` cannot be mapped to C++
---
*/

// https://github.com/dlang/dmd/issues/20047
template Alias20047(T)
{
    static if (T.sizeof == 4)
        alias Alias20047 = T;
}
extern(C++) void func20047(T)(Alias20047!T) {}
enum mangle20047 = func20047!int.mangleof;
