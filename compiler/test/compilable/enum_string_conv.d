// https://github.com/dlang/dmd/issues/17942
struct S
{
    string field;
}

enum s = S("ab");
enum string[1] array = ["ab"];

dstring toDstring(dstring str) => str;

dstring test1() => toDstring(s.field);
wstring test2() => array[0];
const(wchar)* test3() => array[0];

static assert(test1() == "ab"d);
static assert(test2() == "ab"w);
static assert(test3()[0 .. 2] == "ab"w);
