// https://github.com/dlang/dmd/issues/24878

struct S { string name; }

auto names(ref const S s) { return [s.name]; }
auto local(ref const S s) { const(string)[] r = [s.name]; return r; }
auto plain(ref const S s) { return s.name; }

static assert([__traits(getParameterStorageClasses, names, 0)] == ["ref"]);
static assert([__traits(getParameterStorageClasses, local, 0)] == ["ref"]);
static assert([__traits(getParameterStorageClasses, plain, 0)] == ["return", "ref"]);

const(string)[] test()
{
    S s = S("x");
    return names(s);
}

const(string)[] function(ref const S) f = (ref const S s) => [s.name];
