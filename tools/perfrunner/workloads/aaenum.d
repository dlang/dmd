// Indexing a large manifest constant AA at compile time
string gen_aa()
{
    string s;
    static foreach (i; 0 .. 1000)
        s ~= "\"" ~ i.stringof ~ "\": " ~ i.stringof ~ ", ";
    return "[" ~ s ~ "]";
}

enum int[string] aa = mixin(gen_aa());

static foreach (i; 0 .. 100)
    static assert(aa[i.stringof] == i);
