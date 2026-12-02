// https://github.com/dlang/dmd/issues/21271
#define PUSH __pragma(pack(push))
#define PACK  __pragma(pack(1))
#define POP __pragma(pack(pop))

PUSH
PACK
struct S21271_1 {
    int x;
};
_Static_assert(_Alignof(struct S21271_1)==1, "1");
POP
struct S21271_2 {
    int x;
};
_Static_assert(_Alignof(struct S21271_2)==_Alignof(int), "2");

// https://github.com/dlang/dmd/issues/24516
#undef __pragma // let the parser see it, as with MSVC
int f24516(int c)
{
    __pragma(warning(push))
    int x = 0;
    if (c)
        __pragma(warning(disable: 4127)) x = 1;
    { __pragma(warning(pop)) }
    return x;
}
