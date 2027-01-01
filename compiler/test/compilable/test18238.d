// REQUIRED_ARGS: -preview=bitfields
// EXTRA_FILES: imports/imp18238.c
import imports.imp18238;
import core.stdc.config : c_long;

align(1)        // not packed
struct L18238
{
    c_long x : 8;
}

struct M18238
{
    align(1)    // not packed
    c_long x : 8;
}

version (Windows)
{
    static assert(A18238.sizeof == long.sizeof);
    static assert(A18238.alignof == long.alignof);

    static assert(B18238.sizeof == long.sizeof);
    static assert(B18238.alignof == 1);

    static assert(C18238.sizeof == long.sizeof);
    static assert(C18238.alignof == 1);

    static assert(D18238.sizeof == long.sizeof);
    static assert(D18238.alignof == 1);

    static assert(E18238.sizeof == long.sizeof);
    static assert(E18238.alignof == 1);

    static assert(F18238.sizeof == long.sizeof);
    static assert(F18238.alignof == 2);

    static assert(G18238.sizeof == long.sizeof);
    static assert(G18238.alignof == 4);

    static assert(H18238.sizeof == long.sizeof);
    static assert(H18238.alignof == 8);

    static assert(I18238.sizeof == long.sizeof);
    static assert(I18238.alignof == long.alignof);

    static assert(J18238.sizeof == long.sizeof);
    static assert(J18238.alignof == long.alignof);

    static assert(K18238.sizeof == long.sizeof);
    static assert(K18238.alignof == long.alignof);

    static assert(L18238.sizeof == c_long.sizeof);
    static assert(L18238.alignof == c_long.alignof);

    static assert(M18238.sizeof == c_long.sizeof);
    static assert(M18238.alignof == c_long.alignof);
}
else
{
    // a lone long long bitfield with no net attribute effect is allocated
    // in a unit sized by the type's natural alignment, not its sizeof -
    // these differ on i386, where long long is 8 bytes but 4-aligned
    static assert(A18238.sizeof == long.alignof);
    static assert(A18238.alignof == long.alignof);

    static assert(B18238.sizeof == 1);
    static assert(B18238.alignof == 1);

    static assert(C18238.sizeof == 1);
    static assert(C18238.alignof == 1);

    static assert(D18238.sizeof == 1);
    static assert(D18238.alignof == 1);

    static assert(E18238.sizeof == 1);
    static assert(E18238.alignof == 1);

    static assert(F18238.sizeof == 2);
    static assert(F18238.alignof == 2);

    static assert(G18238.sizeof == 4);
    static assert(G18238.alignof == 4);

    static assert(H18238.sizeof == long.sizeof);
    static assert(H18238.alignof == long.sizeof);

    static assert(I18238.sizeof == long.alignof);
    static assert(I18238.alignof == long.alignof);

    static assert(J18238.sizeof == long.alignof);
    static assert(J18238.alignof == long.alignof);

    static assert(K18238.sizeof == long.alignof);
    static assert(K18238.alignof == long.alignof);

    static assert(L18238.sizeof == c_long.sizeof);
    static assert(L18238.alignof == c_long.alignof);

    static assert(M18238.sizeof == c_long.sizeof);
    static assert(M18238.alignof == c_long.alignof);
}
