// https://issues.dlang.org/show_bug.cgi?id=15512
// https://issues.dlang.org/show_bug.cgi?id=19893
// https://issues.dlang.org/show_bug.cgi?id=19920
module cppmangle3;

version (CppRuntime_LLVM)      version = CppMangle_Itanium;
version (CppRuntime_GNU)   version = CppMangle_Itanium;
version (CppRuntime_Microsoft)   version = CppMangle_MSVC;
version (CppRuntime_Sun)         version = CppMangle_Itanium;

extern(C++, "true")
{
}

extern(C++, "__traits")
{
}

extern(C++, "foo")
{
}

int foo; // no name clashing with above namespace

extern(C++, "std", "chrono")
{
    void func();
}

version(CppMangle_MSVC) static assert(func.mangleof == "?func@chrono@std@@YAXXZ");
else                    static assert(func.mangleof == "_ZNSt6chrono4funcEv");

struct Foo
{
    extern(C++, "namespace")
    {
        static void bar();
    }
}

alias Alias(alias a) = a;
alias Alias(T) = T;

static assert(is(Alias!(__traits(parent, Foo.bar)) == Foo));

// https://github.com/dlang/dmd/issues/20454
extern(C++)
{
    struct S20454(T)
    {
        enum E { A }
        struct Inner { struct Deep {} }
    }

    void enum20454(T)(S20454!int.E = S20454!int.E.A) {}
    void deep20454(T)(S20454!int.Inner.Deep) {}
}
version (CppMangle_MSVC)
{
    static assert(enum20454!int.mangleof == "??$enum20454@H@@YAXW4E@?$S20454@H@@@Z");
    static assert(deep20454!int.mangleof == "??$deep20454@H@@YAXUDeep@Inner@?$S20454@H@@@Z");
}
else
{
    static assert(enum20454!int.mangleof == "_Z9enum20454IiEvN6S20454IiE1EE");
    static assert(deep20454!int.mangleof == "_Z9deep20454IiEvN6S20454IiE5Inner4DeepE");
}

extern(C++, "std"):
debug = def;
version = def;

extern(C++, "std")
{
    debug = def;
    version = def;
}

extern(C++, "foo")
extern(C++, "bar")
version = baz;
