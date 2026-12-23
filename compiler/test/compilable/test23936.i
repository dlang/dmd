// https://issues.dlang.org/show_bug.cgi?ide=23936

#pragma pack(push,16)
typedef struct AAATAG {
    int LastExceptionFromRip;
} AAA;
#pragma pack(pop)

#pragma pack(push, 16)
typedef struct {
    long long val;
} BBB;
#pragma pack(pop)


__pragma(pack(push,16))
typedef struct XXXTAG {
    int LastExceptionFromRip;
} XXX;
__pragma(pack(pop))

__pragma(pack(push, 16))
typedef struct {
    long long val;
} YYY;
__pragma(pack(pop))


struct Unpacked { long long val; };

_Static_assert(_Alignof(AAA) == 4, "1");
_Static_assert(_Alignof(BBB) == _Alignof(struct Unpacked), "2");
_Static_assert(_Alignof(XXX) == 4, "3");
_Static_assert(_Alignof(YYY) == _Alignof(struct Unpacked), "4");
