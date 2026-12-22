// https://github.com/dlang/dmd/issues/24730
// REQUIRED_ARGS: -os=osx -betterC
// DISABLED: win32

class C {}

// C's initializer is symbol zero. The class metadata references it from data,
// and taking its address here also exercises a relocation from code.
auto f()
{
    return &__traits(initSymbol, C);
}
