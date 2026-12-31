/*
TEST_OUTPUT:
---
fail_compilation/cppdelegate24874.d(18): Error: variable `cppdelegate24874.dg` cannot have type `extern(C++) int delegate()` because its linkage is `extern(C++)`
fail_compilation/cppdelegate24874.d(18):        delegates are specific to D and do not have a counterpart representation in C or C++
fail_compilation/cppdelegate24874.d(19): Error: variable `cppdelegate24874.S.dg` cannot have type `extern(C++) int delegate()` because its linkage is `extern(C++)`
fail_compilation/cppdelegate24874.d(19):        delegates are specific to D and do not have a counterpart representation in C or C++
fail_compilation/cppdelegate24874.d(20): Error: variable `cppdelegate24874.fp` cannot have type `extern(C++) void function(extern(C++) int delegate())` because its linkage is `extern(C++)`
fail_compilation/cppdelegate24874.d(20):        delegates are specific to D and do not have a counterpart representation in C or C++
fail_compilation/cppdelegate24874.d(21): Error: variable `cppdelegate24874.cdg` cannot have type `extern(C) int delegate()` because its linkage is `extern(C)`
fail_compilation/cppdelegate24874.d(21):        delegates are specific to D and do not have a counterpart representation in C or C++
fail_compilation/cppdelegate24874.d(22): Error: variable `cppdelegate24874.CS.dg` cannot have type `extern(C) int delegate()` because its linkage is `extern(C)`
fail_compilation/cppdelegate24874.d(22):        delegates are specific to D and do not have a counterpart representation in C or C++
---
*/

// https://github.com/dlang/dmd/issues/24874
extern (C++) __gshared int delegate() dg;
extern (C++) struct S { int delegate() dg; }
extern (C++) __gshared void function(int delegate()) fp;
extern (C) __gshared int delegate() cdg;
extern (C) struct CS { int delegate() dg; }

extern (C++) struct SliceOk { int[] a; }
