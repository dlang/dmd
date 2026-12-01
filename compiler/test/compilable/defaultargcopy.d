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
