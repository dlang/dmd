module imports.defaultargcopy;

struct S { private int x; }
private S s;
void f(int a = s.x) {}
