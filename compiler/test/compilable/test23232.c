// https://github.com/dlang/dmd/issues/23232

// C23 6.7.7.4
int f(...) { return 1; }

// C23 6.7.7.4
int g(int x, ...) { return x; }

int call_f(void) { return f(1, 2, 3); }
int call_g(void) { return g(1, 2, 3); }
