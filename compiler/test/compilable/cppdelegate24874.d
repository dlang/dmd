// REQUIRED_ARGS: -o- -Icompilable
// PERMUTE_ARGS:
// EXTRA_FILES: imports/cppdelegate24874a.d
// ARG_SETS: -version=NoHC
// ARG_SETS: -HC -HCf=${RESULTS_DIR}/compilable/cppdelegate24874.h -version=WithHC

import imports.cppdelegate24874a;

version (NoHC)
{
    extern (C++) __gshared int delegate() dg;
    extern (C++) struct S { int delegate() dg; }
    extern (C++) __gshared void function(int delegate()) fp;
    extern (C) __gshared int delegate() cdg;
    extern (C) struct CS { int delegate() dg; }
}

extern (C++) void rootFn() {}
