// REQUIRED_ARGS: -preview=dip1000

struct Schema
{
    int[int] tables;
}
struct S(Schema s)
{
    void g() { cast(void)s.tables; }
}
auto makeSchema() => Schema([0: 0]);
alias Row = S!(makeSchema());

// Manifest constant AAs, used both where code is generated and where it is not
struct T(int[int] aa)
{
    void g() { cast(void) aa; }
}
alias TA = T!([0: 0]);

enum int[string] AA = ["a": 1, "b": 2];
enum NAA = ["n": ["a": 1]];

int useTwice()
{
    auto x = AA, y = AA;
    return x["a"] + y["b"] + AA["a"] + NAA["n"]["a"];
}

void useNested()
{
    int local;
    void inner() { local += AA["b"]; }
    inner();
}

static assert(AA["b"] == 2 && NAA["n"]["a"] == 1);
