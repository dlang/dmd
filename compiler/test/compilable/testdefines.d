// EXTRA_FILES: imports/defines.c
import imports.defines;

static assert(CC == 'c');
static assert(I32 == 3);
static assert(U32 == 4);
static assert(I64 == 5);
static assert(U64 == 6);

static assert(F32 == 7.0f);
static assert(F64 == 8.0);
static assert(F80 == 9.0L);

static assert(SSS == "hello");

static assert(ABC == 12);
static assert(DEF == 17);

static assert(ADD(3, 4) == 7);
static assert(SUB() == 1);

static assert(pr16199_skipped1(5) == 1);
static assert(pr16199_skipped2(6) == 2);
static assert(pr16199_ice == 3);

static assert(pr16199d() == 7);
static assert(pr16199c() == 8);

// https://issues.dlang.org/show_bug.cgi?id=24639
static assert(NEGATIVE_I32 == -1);
static assert(NEGATIVE_U32 == cast(uint)-2);
static assert(NEGATIVE_I64 == -3);
static assert(NEGATIVE_U64 == cast(ulong)-4L);
static assert(NEGATIVE_F32 == -5f);
static assert(NEGATIVE_F64 == -6);
static assert(is(typeof(NEGATIVE_I32) == int));
static assert(is(typeof(NEGATIVE_U32) == uint));
static assert(is(typeof(NEGATIVE_I64) == long));
static assert(is(typeof(NEGATIVE_U64) == ulong));
static assert(is(typeof(NEGATIVE_F32) == float));
static assert(is(typeof(NEGATIVE_F64) == double));

// https://github.com/dlang/dmd/pull/22347 - bare function-like macro calls
static assert(DOUBLE(5) == 10);
static assert(BARE_CALL == 10);      // bare call now works
static assert(PAREN_CALL == 10);     // parenthesized already worked
static assert(WRAPPER(3) == 6);      // function-like macro calling another macro

// leading `~`, e.g. curl.h's `#define CURLSSH_AUTH_ANY ~0`
static assert(TILDE_ZERO == ~0);
static assert(TILDE_CALL == ~10);
static assert(TILDE_TILDE == ~~5);
static assert(TILDE_PAREN == ~(1 | 2));

// leading `!`, same precedence tier as `~`
static assert(NOT_ZERO == !0);
static assert(NOT_CALL == !0);

// numeric literal suffix via ##, e.g. SDL's `#define SDL_UINT64_C(c) c##ULL`
static assert(SUF_LL(5) == 5L);
static assert(SUF_ULL(5) == 5UL);
static assert(SUF_L(5) == 5L);
static assert(SUF_UL(5) == 5UL);
static assert(SUF_I64(5) == 5L);
static assert(SUF_UI64(5) == 5UL);

// bare identifier aliases, e.g. curl.h's `#define CURL_GLOBAL_DEFAULT CURL_GLOBAL_ALL`
static assert(ALIAS_TARGET == 42);
static assert(ALIAS_SOURCE == 42);
static assert(ALIAS_OF_ALIAS == 42);

// bare identifier alias of a `~`/`!` macro, combining both extensions
static assert(ALIAS_OF_TILDE == ~0);
static assert(ALIAS_OF_NOT == !0);
