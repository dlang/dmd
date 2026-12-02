// https://issues.dlang.org/show_bug.cgi?id=22727

int fooc(int a) { return a; }

__stdcall int foostdcall(int a) { return a; }

int __stdcall foostdcall2(int a) { return a; }

#if _MSC_VER
int _stdcall foostdcall3(int a) { return a; } // test issue 24509
typedef int (_cdecl *F)(int); // https://github.com/dlang/dmd/issues/24522
typedef __w64 unsigned int UINT_PTR; // https://github.com/dlang/dmd/issues/24523
void foonoop(int *p) { __noop(p); } // https://github.com/dlang/dmd/issues/24518
#endif

int __stdcall (*fp1)(int a) = &foostdcall;

int (__stdcall *fp2)(int a) = &foostdcall2;

// https://github.com/dlang/dmd/issues/24515
int (__stdcall __stdcall *fp3)(int a) = &foostdcall2;
