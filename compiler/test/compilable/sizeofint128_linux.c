// https://github.com/dlang/dmd/issues/20470

// Headers that guard __int128 usage behind __SIZEOF_INT128__ (as glibc's
// own linux/types.h does) must take their fallback path on Linux, same as
// already done for __APPLE__ and __ANDROID__.

#ifdef __SIZEOF_INT128__
typedef signed __int128 s128;
#else
typedef long long s128;
#endif

_Static_assert(sizeof(s128) == sizeof(long long), "took the fallback path");
