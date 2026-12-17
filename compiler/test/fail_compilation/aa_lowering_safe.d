/*
TEST_OUTPUT:
---
fail_compilation/aa_lowering_safe.d(16): Error: `@safe` function `aa_lowering_safe.ctfeBlock` cannot call `@system` function `core.internal.newaa._d_assocarrayliteralTX!(int, SystemPostblit)`
fail_compilation/aa_lowering_safe.d(11):        which calls `this(this) { }`
$p:druntime/import/core/internal/newaa.d$($n$):        `core.internal.newaa._d_assocarrayliteralTX!(int, SystemPostblit)` is declared here
---
*/
// AA literals are lowered outside of CTFE scopes, so attribute checks see the hook

struct SystemPostblit { int x; this(this) @system {} }

@safe int ctfeBlock()
{
    if (__ctfe)
        return [1: SystemPostblit(1), 2: SystemPostblit(2)][1].x;
    return 0;
}
