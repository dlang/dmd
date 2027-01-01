// EXTRA_FILES: imports/defaultargcopy.d

import imports.defaultargcopy;

enum E : int { a }
int fun();
void g(E e = cast(E) fun()) {}

void main()
{
    f();
    g();
}

// https://github.com/dlang/dmd/issues/24630
struct S24630 { int x; }
class C24630 { this(S24630* p = new S24630()) {} }
void test24630() { auto c = new C24630(); }

int[] newArray(int[] a = new int[__LINE__]) => a;
static assert(newArray().length == __LINE__);
