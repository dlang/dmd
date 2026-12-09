/*
TEST_OUTPUT:
---
fail_compilation/diag12777.d(15): Error: cannot modify `this.v` in `const` function
fail_compilation/diag12777.d(16): Error: cannot modify `this.v` in `immutable` function
fail_compilation/diag12777.d(22): Error: cannot modify `this.v` in `const` function
fail_compilation/diag12777.d(23): Error: cannot modify `this.v` in `immutable` function
fail_compilation/diag12777.d(29): Error: cannot modify `this.v` in `const` function
---
*/

struct S
{
    int v;
    void fun() const     { v++; }
    void gun() immutable { v++; }
}

class C
{
    int v;
    void fun() const     { v++; }
    void gun() immutable { v++; }
}

struct T
{
    immutable int v;
    void fun() const { v++; }
}
