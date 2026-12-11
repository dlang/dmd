/**
 * Checks that a function marked `@nogc` does not invoke the Garbage Collector.
 *
 * Specification: $(LINK2 https://dlang.org/spec/function.html#nogc-functions, No-GC Functions)
 *
 * Copyright:   Copyright (C) 1999-2026 by The D Language Foundation, All Rights Reserved
 * Authors:     $(LINK2 https://www.digitalmars.com, Walter Bright)
 * License:     $(LINK2 https://www.boost.org/LICENSE_1_0.txt, Boost License 1.0)
 * Source:      $(LINK2 https://github.com/dlang/dmd/blob/master/compiler/src/dmd/nogc.d, _nogc.d)
 * Documentation:  https://dlang.org/phobos/dmd_nogc.html
 * Coverage:    https://codecov.io/gh/dlang/dmd/src/master/compiler/src/dmd/nogc.d
 */

module dmd.nogc;

import core.stdc.stdio;

import dmd.aggregate;
import dmd.arraytypes;
import dmd.astenums;
import dmd.attrib;
import dmd.common.outbuffer;
import dmd.declaration;
import dmd.dmodule;
import dmd.dscope;
import dmd.dsymbol : PASS, Dsymbol;
import dmd.dtemplate : isDsymbol;
import dmd.errorsink;
import dmd.escape;
import dmd.expression;
import dmd.expressionsem;
import dmd.func;
import dmd.funcsem : isRootTraitsCompilesScope;
import dmd.globals;
import dmd.hdrgen : toErrMsg;
import dmd.id;
import dmd.identifier;
import dmd.init;
import dmd.location;
import dmd.mtype;
import dmd.rootobject : RootObject, DYNCAST;
import dmd.root.string: fTuple;
import dmd.semantic2;
import dmd.semantic3;
import dmd.tokens;
import dmd.typesem : unqualify, toBasetype, typeSemantic;
import dmd.visitor;
import dmd.visitor.postorder;

/**************************************
 * Look for GC-allocations
 */
extern (C++) final class NOGCVisitor : StoppableVisitor
{
    alias visit = typeof(super).visit;
public:
    FuncDeclaration f;
    Scope* sc;
    bool checkOnly;     // don't print errors
    bool err;
    bool nogcExceptions; // -preview=dip1008 enabled

    extern (D) this(FuncDeclaration f, Scope* sc) scope @safe
    {
        this.f = f;
        this.sc = sc;
    }

    void doCond(Expression exp)
    {
        if (exp)
            walkPostorder(exp, this);
    }

    override void visit(Expression e)
    {
    }

    override void visit(DeclarationExp e)
    {
        // Note that, walkPostorder does not support DeclarationExp today.
        void visitDecl(Dsymbol d)
        {
            if (VarDeclaration v = d.isVarDeclaration())
            {
                if (!(v.storage_class & STC.manifest) && !v.isDataseg() && v._init && !v.isCsymbol())
                {
                    if (ExpInitializer ei = v._init.isExpInitializer())
                    {
                        doCond(ei.exp);
                    }
                }
            }
            else if (AttribDeclaration ad = d.isAttribDeclaration())
            {
                // Don't recurse into anonymous declarations (unions/structs)
                // as their members aren't meant to be processed here
                if (ad.isAnonDeclaration())
                    return;
                if (ad.decl)
                {
                    foreach (s; *ad.decl)
                        visitDecl(s);
                }
            }
        }
        visitDecl(e.declaration);
    }

    /**
     * Register that expression `e` requires the GC
     * Params:
     *   e = expression that uses GC
     *   msg = error message when `e` is used in a `@nogc` function.
     * Returns: `true` if `err` was set, `false` if it's not in a `@nogc` and not checkonly (-betterC)
     */
    private bool setGC(Expression e, const(char)* msg)
    {
        if (sc.debug_ || sc.ctfe || sc.ctfeBlock)
            return false;
        if (checkOnly)
        {
            err = true;
            return true;
        }
        if (sc.setGC(f, e.loc, msg))
        {
            auto eSink = global.errorSink;
            eSink.error(e.loc, "%s causes a GC allocation in `@nogc` %s `%s`", msg, f.kind(), f.toErrMsg());
            err = true;
            return true;
        }
        return false;
    }

    override void visit(CallExp e)
    {
        import dmd.id : Id;
        import core.stdc.stdio : printf;
        if (!e.f)
            return;

        // Treat lowered hook calls as their original expressions.
        auto fd = stripHookTraceImpl(e.f);
        if (fd.ident == Id._d_arraysetlengthT)
        {
            if (setGC(e, "setting this array's `length`"))
                return;
            f.printGCUsage(e.loc, "setting `length` may cause a GC allocation");
        }
        else if (fd.ident == Id.monitorenter)
        {
            const loc = (e.loc !is Loc.initial) ? e.loc : f.loc;
            if (checkNogcSynchronized(f, sc, loc, checkOnly))
                err = true;
        }
    }

    override void visit(ArrayLiteralExp e)
    {
        const dim = e.length;
        if (e.type.toBasetype().isTypeSArray() || dim == 0 || e.onstack)
            return;
        if (setGC(e, "this array literal"))
            return;

        if (checkArrayLiteralEscape(*sc, e, false))
        {
            err = true;
            return;
        }

        if (!global.params.useGC)
        {
            if (!checkOnly)
            {
                auto eSink = global.errorSink;
                version (IN_GCC)
                    eSink.error(e.loc, "this array literal requires the GC and cannot be used with `???`");
                else
                    eSink.error(e.loc, "this array literal requires the GC and cannot be used with `-betterC`");
            }
            err = true;
            return;
        }

        if (!lowerArrayLiteral(e, sc))
        {
            err = true;
            return;
        }

        f.printGCUsage(e.loc, "array literal may cause a GC allocation");
    }

    override void visit(AssocArrayLiteralExp e)
    {
        if (!e.keys.length)
            return;
        if (setGC(e, "this associative array literal"))
            return;
        if (e.lowering)
            walkPostorder(e.lowering, this);
        f.printGCUsage(e.loc, "associative array literal may cause a GC allocation");
    }

    override void visit(NewExp e)
    {
        if (e.placement)
            return;     // placement new doesn't use the GC
        if (e.member && e.member !is f && !e.member.isNogc() && sc.setGC(f, e.loc, null))
        {
            // @nogc-ness is already checked in NewExp::semantic
            return;
        }
        if (e.onstack)
            return;
        if (nogcExceptions && e.thrownew)
            return;                     // separate allocator is called for this, not the GC

        if (setGC(e, "allocating with `new`"))
            return;
        f.printGCUsage(e.loc, "`new` causes a GC allocation");
    }

    override void visit(DeleteExp e)
    {
        if (VarExp ve = e.e1.isVarExp())
        {
            VarDeclaration v = ve.var.isVarDeclaration();
            if (v && v.onstack)
                return; // delete for scope allocated class object
        }

        // Semantic should have already handled this case.
        assert(0);
    }

    override void visit(IndexExp e)
    {
        Type t1b = e.e1.type.toBasetype();
        if (e.modifiable && t1b.ty == Taarray)
        {
            if (setGC(e, "assigning this associative array element"))
                return;
            f.printGCUsage(e.loc, "assigning an associative array element may cause a GC allocation");
        }
    }

    override void visit(AssignExp e)
    {
        if (e.e1.op == EXP.arrayLength)
        {
            if (setGC(e, "setting this array's `length`"))
                return;
            f.printGCUsage(e.loc, "setting `length` may cause a GC allocation");
        }
    }

    override void visit(CatAssignExp e)
    {
        if (checkOnly)
        {
            err = true;
            return;
        }
        if (setGC(e, "appending to this array with operator `~=`"))
            return;
        f.printGCUsage(e.loc, "operator `~=` may cause a GC allocation");
    }

    override void visit(CatExp e)
    {
        if (setGC(e, "concatenating with operator `~`"))
            return;
        f.printGCUsage(e.loc, "operator `~` may cause a GC allocation");
    }
}

Expression checkGC(Expression e, Scope* sc)
{
    // printf("%s checkGC(%s)\n", e.loc.toChars, e.toChars);
    if (e.gcPassDone || sc.ctfeBlock || sc.ctfe || sc.intypeof == 1 || !sc.func)
        return e;

    /* If betterC, allow GC to happen in non-CTFE code.
     * Just don't generate code for it.
     * Detect non-CTFE use of the GC in betterC code.
     */
    const betterC = !global.params.useGC;
    FuncDeclaration f = sc.func;
    scope NOGCVisitor gcv = new NOGCVisitor(f, sc);
    gcv.checkOnly = betterC && (f.type.isTypeFunction().isNogc || f.nogcInprocess);
    gcv.nogcExceptions = sc.previews.dip1008;
    walkPostorder(e, gcv);
    e.gcPassDone = true;

    if (!gcv.err)
        return e;

    if (!betterC)
        return ErrorExp.get();

    // Allow ctfe to use the gc code, but don't let it into the runtime
    f.skipCodegen = true;
    return e;
}

/// Returns: whether GC usage inside `fd` should be printed for the -vgc flag
extern (D) bool vgcEnabled(FuncDeclaration fd)
{
    if (!global.params.v.gc)
        return false;

    Module m = fd.getModule();
    return (m && m.isRoot() && !fd.inUnittest());
}

extern (D) void printGCUsage(FuncDeclaration fd, Loc loc, const(char)* warn)
{
    if (vgcEnabled(fd))
    {
        auto eSink = global.errorSink;
        eSink.message(loc, "vgc: %s", warn);
    }
}

/**
 * Removes `_d_HookTraceImpl` if found from `fd`.
 * This is needed to be able to find hooks that are called though the hook's `*Trace` wrapper.
 * Parameters:
 *  fd = The function declaration to remove `_d_HookTraceImpl` from
 */
private FuncDeclaration stripHookTraceImpl(FuncDeclaration fd)
{
    import dmd.id : Id;
    import dmd.dsymbol : Dsymbol;

    if (fd.ident != Id._d_HookTraceImpl)
        return fd;

    // Get the Hook from the second template parameter
    auto templateInstance = fd.parent.isTemplateInstance;
    RootObject hook = (*templateInstance.tiargs)[1];
    Dsymbol s = hook.isDsymbol();
    assert(s, "Expected _d_HookTraceImpl's second template parameter to be an alias to the hook!");
    return s.isFuncDeclaration;
}

/**************************************
 * The function is doing something that may allocate with the GC,
 * so mark it as not nogc (not no-how).
 *
 * Params:
 *     sc = scope that the GC action is in
 *     fd = function
 *     loc = location of GC action
 *     fmt = format string for error message. Must include "%s `%s`" for the function kind and name.
 *     args = arguments to format string
 *
 * Returns:
 *      true if function is marked as @nogc, meaning a user error occurred
 */
extern (D) bool setGC(Scope* sc, FuncDeclaration fd, Loc loc, const(char)* fmt, RootObject[] args...)
{
    //printf("setGC() %s\n", toChars());
    if (fd.nogcInprocess && fd.semanticRun < PASS.semantic3 && fd._scope)
    {
        fd.semantic2(fd._scope);
        fd.semantic3(fd._scope);
    }

    if (sc && isRootTraitsCompilesScope(sc)) // __traits(compiles, x)
    {
        if (sc.func.isNogcBypassingInference())
        {
            // Message wil be gagged, but still call error() to update global.errors and for
            // -verrors=spec
            string action = fmt ? AttributeViolation(loc, fmt, args).action
                                : "calling a non-`@nogc` function";
            auto eSink = global.errorSink;
            eSink.error(loc, "%.*s is not allowed in a `@nogc` function", action.fTuple.expand);
            return true;
        }
        return false;
    }

    if (fd.nogcInprocess)
    {
        fd.nogcInprocess = false;
        if (fmt)
            fd.nogcViolation = new AttributeViolation(loc, fmt, args); // action that requires GC
        else if (args.length > 0)
        {
            if (auto sa = args[0].isDsymbol())
            {
                if (FuncDeclaration fd2 = sa.isFuncDeclaration())
                {
                    fd.nogcViolation = new AttributeViolation(loc, fd2); // call to non-@nogc function
                }
            }
        }

        fd.type.toTypeFunction().isNogc = false;
        if (fd.fes)
            sc.setGC(fd.fes.func, Loc.init, null, null);
    }
    else if (fd.isNogc())
        return true;
    return false;
}

/**************************************
 * The function calls non-`@nogc` function f, mark it as not nogc.
 * Params:
 *     sc = scope that the GC action is in
 *     fd = function doing the call
 *     f = function being called
 * Returns:
 *      true if function is marked as @nogc, meaning a user error occurred
 */
extern (D) bool setGCCall(Scope* sc, FuncDeclaration fd, FuncDeclaration f)
{
    return sc.setGC(fd, fd.loc, null, f);
}

bool isNogc(FuncDeclaration fd)
{
    //printf("isNogc() %s, inprocess: %d\n", toChars(), !!(flags & FUNCFLAG.nogcInprocess));
    if (fd.nogcInprocess)
        setGC(null, fd, fd.loc, "a cyclic dependency during attribute inference");
    return fd.type.toTypeFunction().isNogc;
}

extern (D) bool isNogcBypassingInference(FuncDeclaration fd)
{
    return !fd.nogcInprocess && fd.isNogc();
}

/// Returns: `true` if `fd` is a destructor or lexically nested inside one.
extern (D) bool isDtorOrNestedInDtor(FuncDeclaration fd)
{
    for (Dsymbol s = fd; s; s = s.toParent())
    {
        auto pfd = s.isFuncDeclaration();
        if (!pfd)
            break;
        if (pfd.isDtorDeclaration() || pfd.isStaticDtorDeclaration())
            return true;
    }
    return false;
}

/// Checks direct `synchronized` usage inside `f` for `@nogc` validity.
/// Rejects all `synchronized` forms in destructors uniformly even when
/// `ClassFlags.hasDtor` is set on the target class, because `@nogc`
/// deprecates/forbids `synchronized` language-wide and runtime `_d_monitorenter`
/// can invoke non-`@nogc` user `Object.Monitor` callbacks or leak on manual dtor calls.
/// Returns: `true` if `@nogc` verification failed.
extern (D) bool checkNogcSynchronized(FuncDeclaration f, Scope* sc, Loc loc, bool checkOnly = false)
{
    if (!sc.debug_ && !sc.ctfe && !sc.ctfeBlock)
    {
        if (checkOnly)
            return true;
        if (f.isNogcBypassingInference() && !f.isDtorOrNestedInDtor())
        {
            global.errorSink.deprecation(loc,
                "using `synchronized` in `@nogc` %s `%s` is deprecated",
                f.kind(), f.toErrMsg());
            markDeprecatedNogcSync(f);
            return false;
        }
        if (sc.setGC(f, loc, "using `synchronized`"))
        {
            global.errorSink.error(loc,
                "using `synchronized` in `@nogc` %s `%s` may use the GC",
                f.kind(), f.toErrMsg());
            return true;
        }
    }
    if (!sc.ctfe && !sc.ctfeBlock)
        f.printGCUsage(loc, "`synchronized` may use the GC");
    return false;
}

/// Checks a `@nogc` callee `f` from `sc.func` for deprecated `synchronized` propagation,
/// deferring unresolved forward-referenced callees instead of forcing premature `semantic3`.
/// Returns: `true` if an error occurred on `sc.func`.
extern (D) bool checkNogcSyncCallee(FuncDeclaration f, ref Loc loc, Scope* sc)
{
    if (f.hasDeprecatedNogcSync)
    {
        if (sc.func.isDtorOrNestedInDtor())
        {
            if (isRootTraitsCompilesScope(sc) ? sc.func.isNogcBypassingInference() : sc.setGCCall(sc.func, f))
            {
                if (loc == Loc.initial)
                    loc = sc.func.loc;
                global.errorSink.error(loc,
                    "`@nogc` %s `%s` cannot call %s `%s` which uses deprecated `synchronized`",
                    sc.func.kind(), sc.func.toPrettyChars(), f.kind(), f.toPrettyChars());
                return true;
            }
        }
        else if (sc.func.isNogcBypassingInference() || sc.func.nogcInprocess)
        {
            markDeprecatedNogcSync(sc.func);
        }
        return false;
    }

    // Never register edges from a speculative/gagged caller onto a non-speculative
    // callee whose semantic3 runs later after gagging ends.
    const callerSpeculative = sc.traitsCompiles || sc.intypeof || global.gag > 0 ||
        sc.func.skipCodegen || sc.func.isSpeculative() !is null;
    const calleeSpeculative = f.skipCodegen || f.isSpeculative() !is null;
    if ((sc.func.isNogcBypassingInference() || sc.func.nogcInprocess) &&
        !isRootTraitsCompilesScope(sc) &&
        (!callerSpeculative || calleeSpeculative) &&
        ((f.semanticRun < PASS.semantic3done && f.fbody && !f.inNonRoot()) || f.hasPendingNogcSync))
    {
        sc.func.hasPendingNogcSync = true;
        if (!f.nogcSyncCallers)
            f.nogcSyncCallers = new NogcSyncCallers();
        foreach (ref existing; f.nogcSyncCallers.items)
        {
            if (existing.func is sc.func && (!sc.func.isDtorOrNestedInDtor() || existing.loc == loc))
                return false;
        }
        f.nogcSyncCallers.items ~= NogcSyncCaller(sc.func, loc);
    }
    return false;
}

private extern (D) bool invalidateInferredNogc(FuncDeclaration caller, Loc loc, FuncDeclaration callee)
{
    if (caller.nogcInprocess)
    {
        caller.nogcInprocess = false;
        if (!caller.nogcViolation)
            caller.nogcViolation = new AttributeViolation(loc, callee);
        caller.type.toTypeFunction().isNogc = false;
        return true;
    }
    if (!caller.nogcInferred && !caller.isGenerated)
        return false;

    auto tf = caller.type.isTypeFunction();
    if (!tf || !tf.isNogc)
        return false;

    if (!caller.nogcViolation)
        caller.nogcViolation = new AttributeViolation(loc, callee);

    auto tf2 = cast(TypeFunction) tf.copy();
    tf2.isNogc = false;
    tf2.deco = null;
    if (auto sc = caller._scope)
    {
        auto sc2 = sc.push();
        sc2.stc = STC.none;
        sc2.linkage = caller._linkage;
        caller.type = tf2.typeSemantic(caller.loc, sc2);
        sc2.pop();
    }
    else
    {
        caller.type = tf2;
    }
    return true;
}

private extern (D) void propagateDeprecatedNogcSync(FuncDeclaration f)
{
    auto callers = f.nogcSyncCallers;
    if (!callers)
        return;
    f.nogcSyncCallers = null;

    foreach (ref edge; callers.items)
    {
        auto caller = edge.func;
        auto loc = (edge.loc == Loc.initial) ? caller.loc : edge.loc;
        if (!f.isNogc())
        {
            if (invalidateInferredNogc(caller, loc, f))
                propagateDeprecatedNogcSync(caller);
            else if (caller.isNogc())
            {
                global.errorSink.error(loc,
                    "`@nogc` %s `%s` cannot call non-@nogc %s `%s`",
                    caller.kind(), caller.toPrettyChars(), f.kind(), f.toPrettyChars());
            }
        }
        else if (caller.isDtorOrNestedInDtor())
        {
            if (invalidateInferredNogc(caller, loc, f))
                propagateDeprecatedNogcSync(caller);
            else if (caller.isNogc())
            {
                global.errorSink.error(loc,
                    "`@nogc` %s `%s` cannot call %s `%s` which uses deprecated `synchronized`",
                    caller.kind(), caller.toPrettyChars(), f.kind(), f.toPrettyChars());
            }
        }
        else if (!caller.hasDeprecatedNogcSync)
        {
            caller.hasDeprecatedNogcSync = true;
            propagateDeprecatedNogcSync(caller);
        }
    }
}

private extern (D) void markDeprecatedNogcSync(FuncDeclaration f)
{
    if (f.hasDeprecatedNogcSync)
        return;
    f.hasDeprecatedNogcSync = true;
    propagateDeprecatedNogcSync(f);
}
