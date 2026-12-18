// https://issues.dlang.org/show_bug.cgi?id=22342
// https://github.com/dlang/dmd/issues/23232
// C23 6.7.7.4 allows a parameter-type-list of just `...`, no named parameter required

void func(...);

int f(...) { return 1; }
int g(int x, ...) { return x; }

int call_f(void) { return f(1, 2, 3); }
int call_g(void) { return g(1, 2, 3); }
