/* */

#define CC 'c'
_Static_assert(CC == 'c', "1");

#define I32 3
_Static_assert(I32 == 3, "3");

#define U32 4U
_Static_assert(U32 == 4U, "4");

#define I64 5L
_Static_assert(I64 == 5U, "5");

#define U64 6UL
_Static_assert(U64 == 6UL, "6");

#define F32 7.0f
_Static_assert(F32 == 7.0f, "7");

#define F64 8.0f
_Static_assert(F64 == 8.0, "8");

#define F80 9.0f
_Static_assert(F80 == 9.0L, "9");

#define SSS "hello"
_Static_assert(SSS[0] == 'h', "10");

#define ABC 12
#define GHI (size) abbadabba
#define DEF (ABC + 5)

#define ADD(a, b) a + b
#define SUB() 3 - 2

#define NO_BODY()
#define NO_BODY_PARAMS(a, b)
#define DO_WHILE() do { } while(0)

#define pr16199_trigger(cond,func,args) _Generic (cond, default: func args)
#define pr16199_skipped1(a) (1)
#define pr16199_skipped2(b) (2)
#define pr16199_ice         0x3

#define M16199Ea(TYPE) (TYPE __x;)
#define M16199E(X,S,M) ({ M16199Ea(S *); })

#define M16199Da(TYPE,VAR) ((TYPE)(VAR))
#define M16199D(X,S,M) ({ int *__x = (X); M16199Da(S *, __x); })
int pr16199d() { return 7; }

#define M16199C(X,S,M) ({ int __x; })
int pr16199c()
{
    return 8;
}

// https://issues.dlang.org/show_bug.cgi?id=24639
#define NEGATIVE_I32 -1
#define NEGATIVE_U32 -2U
#define NEGATIVE_I64 -3LL
#define NEGATIVE_U64 -4LLU
#define NEGATIVE_F32 -5.0f
#define NEGATIVE_F64 -6.0

// https://github.com/dlang/dmd/pull/22347 - bare function-like macro calls
#define DOUBLE(x) ((x) * 2)
#define BARE_CALL DOUBLE(5)          // bare function-like macro call (no outer parens)
#define PAREN_CALL (DOUBLE(5))       // parenthesized call (already works)
#define WRAPPER(x) DOUBLE(x)         // function-like macro calling another macro

// leading `~`, e.g. curl.h's `#define CURLSSH_AUTH_ANY ~0`
#define TILDE_ZERO ~0
#define TILDE_CALL ~DOUBLE(5)
#define TILDE_TILDE ~~5       // double complement
#define TILDE_PAREN ~(1 | 2)  // tilde over a parenthesized sub-expression

// leading `!`, same precedence tier as `~`
#define NOT_ZERO !0
#define NOT_CALL !DOUBLE(0)

// numeric literal suffix via ##, e.g. SDL's `#define SDL_UINT64_C(c) c##ULL`
#define SUF_LL(c) c##LL
#define SUF_ULL(c) c##ULL
#define SUF_L(c) c##L
#define SUF_UL(c) c##UL
#define SUF_I64(c) c##i64
#define SUF_UI64(c) c##ui64
#define SUF_UNKNOWN(c) c##bar        // unrecognized suffix, still dropped
#define SUF_JOIN2(a,b) a##b          // two parameters, still dropped

// bare identifier aliases, e.g. curl.h's `#define CURL_GLOBAL_DEFAULT CURL_GLOBAL_ALL`
#define ALIAS_TARGET 42
#define ALIAS_SOURCE ALIAS_TARGET    // bare identifier alias (no outer parens)
#define ALIAS_OF_ALIAS ALIAS_SOURCE  // alias of an alias

// bare identifier alias of a `~`/`!` macro, combining both extensions
#define ALIAS_OF_TILDE TILDE_ZERO
#define ALIAS_OF_NOT NOT_ZERO
