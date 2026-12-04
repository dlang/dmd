// https://issues.dlang.org/show_bug.cgi?id=22631

enum E : char { A = 3, B };

_Static_assert(sizeof(enum E) == 1, "1");
_Static_assert(A == 3, "2");


// https://issues.dlang.org/show_bug.cgi?id=22705

enum L: long long {
    L_A = 1,
};

enum U: unsigned long long {
    U_A = 1,
};

enum U2: unsigned {
    U2_A = 1,
};

enum U3: unsigned long {
    U3_A = 1,
};

// https://issues.dlang.org/show_bug.cgi?id=23801

enum
{
    X = ~1ull,
    Y,
};

_Static_assert(X == ~1ull, "3");
_Static_assert(Y == ~1ull + 1, "4");

// https://github.com/dlang/dmd/issues/24520

typedef enum E24520 E24520;
E24520 *p24520;

struct Holder24520 { E24520 *p; };

int f24520(struct Holder24520 *h)
{
    return h->p == p24520;
}

enum E24520 { E24520_A };

int g24520(void) { return E24520_A; }

// https://github.com/dlang/dmd/issues/24519

typedef enum { } E24519;
enum F24519 { } f24519;

E24519 e24519;

_Static_assert(sizeof(E24519) == sizeof(int), "5");
_Static_assert(sizeof(F24519) == sizeof(int), "6");
