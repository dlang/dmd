/**
 * Performs inlining, which is an optimization pass enabled with the `-inline` flag.
 *
 * The AST is traversed, and every function call is considered for inlining using `inlinecost.d`.
 * The function call is then inlined if this cost is below a threshold.
 *
 * Copyright:   Copyright (C) 1999-2026 by The D Language Foundation, All Rights Reserved
 * Authors:     $(LINK2 https://www.digitalmars.com, Walter Bright)
 * License:     $(LINK2 https://www.boost.org/LICENSE_1_0.txt, Boost License 1.0)
 * Source:    $(LINK2 https://github.com/dlang/dmd/blob/master/compiler/src/dmd/inline.d, _inline.d)
 * Documentation:  https://dlang.org/phobos/dmd_inline.html
 * Coverage:    https://codecov.io/gh/dlang/dmd/src/master/compiler/src/dmd/inline.d
 */

module dmd.inline;

import core.stdc.stdio;
import core.stdc.string;

import dmd.aggregate;
import dmd.arraytypes;
import dmd.astenums;
import dmd.attrib;
import dmd.declaration;
import dmd.dmodule;
import dmd.dscope;
import dmd.dstruct;
import dmd.cond : Include;
import dmd.dsymbol;
import dmd.dsymbolsem;
import dmd.dtemplate;
import dmd.expression;
import dmd.expressionsem : canElideCopy, expressionSemantic, semanticTypeInfo;
import dmd.errorsink;
import dmd.func;
import dmd.funcsem;
import dmd.globals;
import dmd.hdrgen;
import dmd.id;
import dmd.identifier;
import dmd.init;
import dmd.initsem;
import dmd.location;
import dmd.mtype;
import dmd.opover;
import dmd.printast;
import dmd.statement;
import dmd.tokens;
import dmd.typesem;
import dmd.visitor;
import dmd.visitor.postorder;
import dmd.inlinecost;

/***********************************************************
 * Scan for always-inline functions in Module m to be inlined,
 * and inline them in situ.
 *
 * Params:
 *    m = module to scan
 *    eSink = where to report errors
 */
public void inlineScanPragmaInline(Module m, ErrorSink eSink)
{
    if (m.semanticRun != PASS.semantic3done)
        return;

    inlineScanModule(m, PASS.inlinePragma, eSink);
}

/***********************************************************
 * Scan all functions in Module m and try to inline them in situ.
 *
 * Params:
 *    m = module to scan
 *    eSink = where to report errors
 */
public void inlineScanAllFunctions(Module m, ErrorSink eSink)
{
    if (m.semanticRun != PASS.semantic3done && m.semanticRun != PASS.inlinePragma)
        return;

    inlineScanModule(m, PASS.inlineAll, eSink);
}

public Expression inlineCopy(Expression e, Scope* sc)
{
    scope ids = new InlineDoState(null, sc.parent, false);
    ids.sc = sc;
    return doInlineAs!Expression(e, ids);
}

private:



enum LOG = false;
enum CANINLINE_LOG = false;
enum EXPANDINLINE_LOG = false;


/***********************************************************
 * Represent a context to inline statements and expressions.
 *
 * Todo:
 *  It would be better to make foundReturn an instance field of DoInlineAs visitor class,
 *  like as DoInlineAs!Result.result field, because it's one another result of inlining.
 *  The best would be to return a pair of result Expression and a bool value as foundReturn
 *  from doInlineAs function.
 */
private final class InlineDoState
{
    // inline target
    FuncDeclaration fd; // function being inlined (old parent)
    Dsymbol parent;     // new parent
    bool propagateNRVO;

    // inline context
    Expression esetup;  // expression that sets up call site
    Expression eparams; // expression that binds parameters
    Expression eret;    // expression returned to in case of NRVO
    VarDeclaration vthis;
    Dsymbols from;      // old Dsymbols
    Dsymbols to;        // parallel array of new Dsymbols
    Scope* sc;

    // inline result
    bool foundReturn;

    this(FuncDeclaration fd, Dsymbol parent, bool propagateNRVO) scope
    {
        this.fd = fd;
        this.parent = parent;
        this.propagateNRVO = propagateNRVO;
    }

    void setupNRVO(Expression e)
    {
        if (e.isVarExp())
        {
            eret = e;
            return;
        }

        // Use a pointer to the expression (field or static array) to be initialized.
        auto tmp = Identifier.generateId("__retptr");
        auto vd = new VarDeclaration(fd.loc, e.type.pointerTo(), tmp, null);
        vd.storage_class |= STC.temp;
        vd._linkage = LINK.d;
        vd.parent = parent;

        auto ce = new ConstructExp(fd.loc, vd, new AddrExp(fd.loc, e, vd.type));
        ce.type = vd.type;
        vd._init = new ExpInitializer(e.loc, ce);

        auto de = new DeclarationExp(fd.loc, vd);
        de.type = Type.tvoid;

        esetup = Expression.combine(esetup, de);
        eret = new PtrExp(fd.loc, new VarExp(fd.loc, vd));
        eret.type = e.type;
    }

    void setupThis(Expression e, VarDeclaration vthis2 = null)
    {
        Expression e0;
        e = Expression.extractLast(e, e0);

        if (vthis2)
        {
            // void*[2] __this = [ethis, this]
            if (e.type.ty == Tstruct)
            {
                // &ethis
                Type t = e.type.pointerTo();
                e = new AddrExp(e.loc, e);
                e.type = t;
            }
            auto elements = new Expressions(2);
            (*elements)[0] = e;
            (*elements)[1] = new NullExp(Loc.initial, Type.tvoidptr);
            Expression ae = new ArrayLiteralExp(vthis2.loc, vthis2.type, elements);
            Expression ce = new ConstructExp(vthis2.loc, vthis2, ae);
            ce.type = vthis2.type;
            vthis2._init = new ExpInitializer(vthis2.loc, ce);
            esetup = Expression.combine(esetup, e0);
            vthis = vthis2;
            return;
        }

        if (auto ve = e.isVarExp())
        {
            esetup = Expression.combine(esetup, e0);
            vthis = ve.var.isVarDeclaration();
            return;
        }

        if (e.type.ty == Tpointer)
        {
            Type t = e.type.nextOf();
            e = new PtrExp(e.loc, e);
            e.type = t;
        }

        vthis = new VarDeclaration(fd.loc, e.type, Id.This, null);
        vthis._linkage = LINK.d;
        vthis.parent = parent;

        if (e.isStructLiteralExp())
        {
            vthis.storage_class = STC.rvalue;

            if (fd.isCtorDeclaration() && propagateNRVO)
                vthis.nrvo = true;
        }
        else if (e.type.ty != Tclass)
        {
            vthis.storage_class = STC.ref_;
        }

        auto ce = new ConstructExp(fd.loc, vthis, e);
        ce.type = vthis.type;
        vthis._init = new ExpInitializer(fd.loc, ce);

        auto de = new DeclarationExp(fd.loc, vthis);
        de.type = Type.tvoid;

        esetup = Expression.combine(esetup, e0, de);
    }

    void setupParams(Expressions* arguments, out bool again)
    {
        assert(fd.parameters.length == arguments.length);

        foreach (i; 0 .. arguments.length)
        {
            auto vfrom = (*fd.parameters)[i];
            auto arg = (*arguments)[i];

            auto vto = new VarDeclaration(vfrom.loc, vfrom.type, vfrom.ident, null);
            vto.storage_class |= vfrom.storage_class & (STC.temp | STC.IOR | STC.lazy_ | STC.nodtor);
            vto._linkage = vfrom._linkage;
            vto.parent = parent;
            //printf("vto = '%s', vto.storage_class = x%x\n", vto.toChars(), vto.storage_class);
            //printf("vto.parent = '%s'\n", parent.toChars());

            if (VarExp ve = arg.isVarExp())
            {
                VarDeclaration va = ve.var.isVarDeclaration();
                if (va && va.isArgDtorVar)
                {
                    assert(vto.storage_class & STC.nodtor);
                    // The destructor is called on va so take it by ref
                    vto.storage_class |= STC.ref_;
                }
            }

            if (arg.rvalue)
                vto.storage_class |= STC.ref_;

            // Even if vto is STC.lazy_, `vto = arg` is handled correctly in glue layer.
            auto be = new BlitExp(vto.loc, vto, arg);
            be.type = vto.type;
            vto._init = new ExpInitializer(vfrom.loc, be);

            from.push(vfrom);
            to.push(vto);

            auto de = new DeclarationExp(Loc.initial, vto);
            de.type = Type.tvoid;

            eparams = Expression.combine(eparams, de);

            /* If function pointer or delegate parameters are present,
             * inline scan again because if they are initialized to a symbol,
             * any calls to the fp or dg can be inlined.
             */
            if (vfrom.type.ty == Tdelegate || vfrom.type.isPtrToFunction())
            {
                if (auto ve = arg.isVarExp())
                {
                    if (ve.var.isFuncDeclaration())
                        again = true;
                }
                else if (auto se = arg.isSymOffExp())
                {
                    if (se.var.isFuncDeclaration())
                        again = true;
                }
                else if (arg.op == EXP.function_ || arg.op == EXP.delegate_)
                    again = true;
            }
        }
    }
}

private Expression combineInlineSequence(Expression e1, Expression e2)
{
    auto result = Expression.combine(e1, e2);
    if (result)
        if (auto ce = result.isCommaExp())
            ce.isInlineSequence = true;
    return result;
}

/***********************************************************
 * Perform the inlining from (Statement or Expression) to (Statement or Expression).
 *
 * Inlining is done by:
 *  - Converting to an Expression
 *  - Copying the trees of the function to be inlined
 *  - Renaming the variables
 */
private extern (C++) final class DoInlineAs(Result) : Visitor
if (is(Result == Statement) || is(Result == Expression))
{
    alias visit = Visitor.visit;
public:
    InlineDoState ids;
    Result result;

    enum asStatements = is(Result == Statement);

    extern (D) this(InlineDoState ids) scope
    {
        this.ids = ids;
    }

    // Statement -> (Statement | Expression)

    override void visit(Statement s)
    {
        printf("Statement.doInlineAs!%s()\n%s\n", Result.stringof.ptr, s.toChars());
        fflush(stdout);
        assert(0); // default is we can't inline it
    }

    override void visit(ExpStatement s)
    {
        static if (LOG)
        {
            if (s.exp)
                printf("ExpStatement.doInlineAs!%s() '%s'\n", Result.stringof.ptr, s.exp.toChars());
        }

        auto exp = doInlineAs!Expression(s.exp, ids);
        static if (asStatements)
            result = new ExpStatement(s.loc, exp);
        else
            result = exp;
    }

    override void visit(CompoundStatement s)
    {
        //printf("CompoundStatement.doInlineAs!%s() %d\n", Result.stringof.ptr, s.statements.length);
        static if (asStatements)
        {
            auto as = Statements();
            as.reserve(s.statements.length);
        }

        foreach (i, sx; s.statements)
        {
            if (!sx)
                continue;
            static if (asStatements)
            {
                as.push(doInlineAs!Statement(sx, ids));
            }
            else
            {
                /* Specifically allow:
                 *  if (condition)
                 *      return exp1;
                 *  return exp2;
                 */
                IfStatement ifs;
                Statement s3;
                if ((ifs = sx.isIfStatement()) !is null &&
                    ifs.ifbody &&
                    ifs.ifbody.endsWithReturnStatement() &&
                    !ifs.elsebody &&
                    i + 1 < s.statements.length &&
                    (s3 = s.statements[i + 1]) !is null &&
                    s3.endsWithReturnStatement()
                   )
                {
                    /* Rewrite as ?:
                     */
                    auto econd = doInlineAs!Expression(ifs.condition, ids);
                    assert(econd);
                    auto e1 = doInlineAs!Expression(ifs.ifbody, ids);
                    assert(ids.foundReturn);
                    auto e2 = doInlineAs!Expression(s3, ids);
                    assert(e2);
                    Expression e = new CondExp(econd.loc, econd, e1, e2);
                    e.type = e1.type;
                    if (e.type.ty == Ttuple)
                    {
                        e1.type = Type.tvoid;
                        e2.type = Type.tvoid;
                        e.type = Type.tvoid;
                    }
                    result = combineInlineSequence(result, e);
                }
                else
                {
                    ids.foundReturn = false;
                    auto e = doInlineAs!Expression(sx, ids);
                    result = combineInlineSequence(result, e);
                }
            }

            if (ids.foundReturn)
                break;
        }

        static if (asStatements)
            result = new CompoundStatement(s.loc, as.move());
    }

    override void visit(UnrolledLoopStatement s)
    {
        //printf("UnrolledLoopStatement.doInlineAs!%s() %d\n", Result.stringof.ptr, s.statements.length);
        static if (asStatements)
        {
            auto as = Statements();
            as.reserve(s.statements.length);
        }

        foreach (sx; s.statements)
        {
            if (!sx)
                continue;
            auto r = doInlineAs!Result(sx, ids);
            static if (asStatements)
                as.push(r);
            else
                result = combineInlineSequence(result, r);

            if (ids.foundReturn)
                break;
        }

        static if (asStatements)
            result = new UnrolledLoopStatement(s.loc, as.move());
    }

    override void visit(ScopeStatement s)
    {
        //printf("ScopeStatement.doInlineAs!%s() %d\n", Result.stringof.ptr, s.statement.length);
        auto r = doInlineAs!Result(s.statement, ids);
        static if (asStatements)
            result = new ScopeStatement(s.loc, r, s.endloc);
        else
            result = r;
    }

    override void visit(IfStatement s)
    {
        assert(!s.param);
        auto econd = doInlineAs!Expression(s.condition, ids);
        assert(econd);

        auto ifbody = doInlineAs!Result(s.ifbody, ids);
        bool bodyReturn = ids.foundReturn;

        ids.foundReturn = false;
        auto elsebody = doInlineAs!Result(s.elsebody, ids);

        static if (asStatements)
        {
            result = new IfStatement(s.loc, s.param, econd, ifbody, elsebody, s.endloc);
        }
        else
        {
            alias e1 = ifbody;
            alias e2 = elsebody;
            if (e1 && e2)
            {
                result = new CondExp(econd.loc, econd, e1, e2);
                result.type = e1.type;
                if (result.type.ty == Ttuple)
                {
                    e1.type = Type.tvoid;
                    e2.type = Type.tvoid;
                    result.type = Type.tvoid;
                }
            }
            else if (e1)
            {
                result = new LogicalExp(econd.loc, EXP.andAnd, econd, e1);
                result.type = Type.tvoid;
            }
            else if (e2)
            {
                result = new LogicalExp(econd.loc, EXP.orOr, econd, e2);
                result.type = Type.tvoid;
            }
            else
            {
                result = econd;
            }
        }
        ids.foundReturn = ids.foundReturn && bodyReturn;
    }

    override void visit(ReturnStatement s)
    {
        //printf("ReturnStatement.doInlineAs!%s() '%s'\n", Result.stringof.ptr, s.exp ? s.exp.toChars() : "");
        ids.foundReturn = true;

        auto exp = doInlineAs!Expression(s.exp, ids);
        if (!exp) // https://issues.dlang.org/show_bug.cgi?id=14560
                  // 'return' must not leave in the expand result
            return;

        if (ids.eret)
        {
            /* Perform RVO emplacement into eret.
             * Iterate over branches, recognize S().__ctor() and
             * generate (eret) = S(), (eret).__ctor().
             * Otherwise, generate (eret) = (exp).
             */
            exp.foreachBranch((ref Expression leaf)
            {
                if (auto ce = leaf.isCallExp())
                    if (auto dve = ce.e1.isDotVarExp())
                        if (dve.var.isCtorDeclaration() && dve.e1.isStructLiteralExp())
                        {
                            leaf = new ConstructExp(s.loc, ids.eret.copy(), dve.e1);
                            leaf.type = ids.eret.type;
                            dve.e1 = ids.eret.copy();
                            leaf = Expression.combine(leaf, ce);
                            return;
                        }

                leaf = new ConstructExp(s.loc, ids.eret.copy(), leaf);
                leaf.type = ids.eret.type;
            });
        }

        static if (asStatements)
        {
            /* Any return statement should be the last statement in the function being
             * inlined, otherwise things shouldn't have gotten this far. Since the
             * return value is being ignored (otherwise it wouldn't be inlined as a statement)
             * we only need to evaluate `exp` for side effects.
             * Already disallowed this if `exp` produces an object that needs destruction -
             * an enhancement would be to do the destruction here.
             */
            result = new ExpStatement(s.loc, exp);
        }
        else
        {
            auto tf = ids.fd.type.isTypeFunction();

            /* If a struct or a static array is being returned, and
             * it is not returned by RVO or by reference, and
             * it cannot be elided or the elision could mutate
             * an immutable variable, then copy the returned value.
             */
            if ((exp.type.ty == Tstruct || exp.type.ty == Tsarray) &&
                !(ids.eret || ids.fd.isNRVO) &&
                !(ids.fd.isCtorDeclaration() || tf.isRef) &&
                (!canElideCopy(s.exp, tf.nextOf()) ||
                 !exp.type.isMutable() && tf.nextOf().isMutable()))
            {
                /* If the inlined function returns a copy of a struct,
                 * and then the return value is used subsequently as an
                 * lvalue, as in a struct return that is then used as a 'this'.
                 * Taking the address of the return value will be taking the address
                 * of the original, not the copy. Fix this by assigning the return value to
                 * a temporary, then returning the temporary. If the temporary is used as an
                 * lvalue, it will work.
                 * This only happens with struct/sarray returns.
                 * See https://issues.dlang.org/show_bug.cgi?id=2127 for an example.
                 *
                 * On constructor call making __inlineretval is merely redundant, because
                 * the returned reference is exactly same as vthis, and the 'this' variable
                 * already exists at the caller side.
                 *
                 * Generate a new variable to hold the result and initialize it with the
                 * inlined body of the function:
                 *   tret __inlineretval = e;
                 */
                auto ei = new ExpInitializer(s.loc, exp);
                auto tmp = Identifier.generateId("__inlineretval");
                auto vd = new VarDeclaration(s.loc, tf.next, tmp, ei);
                vd.storage_class = STC.temp | (tf.isRef ? STC.ref_ : STC.rvalue);
                vd._linkage = tf.linkage;
                vd.parent = ids.parent;

                ei.exp = new ConstructExp(s.loc, vd, exp);
                ei.exp.type = vd.type;

                auto de = new DeclarationExp(s.loc, vd);
                de.type = Type.tvoid;

                // Chain the two together:
                //   ( typeof(return) __inlineretval = ( inlined body )) , __inlineretval
                exp = Expression.combine(de, new VarExp(s.loc, vd));
            }

            result = exp;
        }
    }

    override void visit(ImportStatement s)
    {
        //printf("ImportStatement.doInlineAs!%s()\n", Result.stringof.ptr);
    }

    override void visit(ForStatement s)
    {
        //printf("ForStatement.doInlineAs!%s()\n", Result.stringof.ptr);
        static if (asStatements)
        {
            auto sinit = doInlineAs!Statement(s._init, ids);
            auto scond = doInlineAs!Expression(s.condition, ids);
            auto sincr = doInlineAs!Expression(s.increment, ids);
            auto sbody = doInlineAs!Statement(s._body, ids);
            result = new ForStatement(s.loc, sinit, scond, sincr, sbody, s.endloc);
        }
        else
            result = null;  // cannot be inlined as an Expression
    }

    override void visit(ThrowStatement s)
    {
        //printf("ThrowStatement.doInlineAs!%s() '%s'\n", Result.stringof.ptr, s.exp.toChars());
        static if (asStatements)
            result = new ThrowStatement(s.loc, doInlineAs!Expression(s.exp, ids));
        else
        {
            result = new ThrowExp(s.loc, doInlineAs!Expression(s.exp, ids));
            result.type = Type.tnoreturn;
        }
    }

    // Expression -> (Statement | Expression)

    static if (asStatements)
    {
        override void visit(Expression e)
        {
            result = new ExpStatement(e.loc, doInlineAs!Expression(e, ids));
        }
    }
    else
    {
        /******************************
         * Perform doInlineAs() on an array of Expressions.
         */
        Expressions* arrayExpressionDoInline(Expressions* a)
        {
            if (!a)
                return null;

            auto newa = new Expressions(a.length);

            foreach (i; 0 .. a.length)
            {
                (*newa)[i] = doInlineAs!Expression((*a)[i], ids);
            }
            return newa;
        }

        override void visit(Expression e)
        {
            //printf("Expression.doInlineAs!%s(%s): %s\n", Result.stringof.ptr, EXPtoString(e.op).ptr, e.toChars());
            result = e.copy();
        }

        override void visit(DefaultInitExp e)
        {
            // This path is reached only for default arguments gettin an `inlineCopy` for a call
            // During the -inline pass, DefaultInitExp is resolved already
            assert(ids.sc);
            result = e.syntaxCopy().expressionSemantic(ids.sc);
        }

        override void visit(SymOffExp e)
        {
            //printf("SymOffExp.doInlineAs!%s(%s)\n", Result.stringof.ptr, e.toChars());
            if (ids.eret && ids.fd &&
                (ids.fd.isNRVO && e.var == ids.fd.nrvo_var || e.var.nrvo))
            {
                // Deoptimize here and turn SymOffExp back into (&( eret ) + offset),
                // because eret might have no symbol.
                result = new AddrExp(e.loc, ids.eret.copy());
                result.type = e.type;

                if (e.offset)
                {
                    auto ie = new IntegerExp(e.loc, e.offset, Type.tsize_t);
                    result = new AddExp(e.loc, result, ie);
                    result.type = e.type;
                }

                return;
            }
            foreach (i; 0 .. ids.from.length)
            {
                if (e.var != ids.from[i])
                    continue;
                auto se = e.copy().isSymOffExp();
                se.var = ids.to[i].isDeclaration();
                result = se;
                return;
            }
            result = e;
        }

        override void visit(VarExp e)
        {
            //printf("VarExp.doInlineAs!%s(%s)\n", Result.stringof.ptr, e.toChars());
            if (ids.eret && ids.fd &&
                (ids.fd.isNRVO && e.var == ids.fd.nrvo_var || e.var.nrvo))
            {
                result = ids.eret.copy();
                return;
            }
            foreach (i; 0 .. ids.from.length)
            {
                if (e.var != ids.from[i])
                    continue;
                auto ve = e.copy().isVarExp();
                ve.var = ids.to[i].isDeclaration();
                result = ve;
                return;
            }
            if (ids.fd && e.var == ids.fd.vthis)
            {
                result = new VarExp(e.loc, ids.vthis);
                if (ids.fd.hasDualContext)
                    result = new AddrExp(e.loc, result);
                result.type = e.type;
                return;
            }

            /* Inlining context pointer access for nested referenced variables.
             * For example:
             *      auto fun() {
             *        int i = 40;
             *        auto foo() {
             *          int g = 2;
             *          struct Result {
             *            auto bar() { return i + g; }
             *          }
             *          return Result();
             *        }
             *        return foo();
             *      }
             *      auto t = fun();
             * 'i' and 'g' are nested referenced variables in Result.bar(), so:
             *      auto x = t.bar();
             * should be inlined to:
             *      auto x = *(t.vthis.vthis + i.voffset) + *(t.vthis + g.voffset)
             */
            auto v = e.var.isVarDeclaration();
            if (v && v.nestedrefs.length && ids.vthis)
            {
                Dsymbol s = ids.fd;
                auto fdv = v.toParent().isFuncDeclaration();
                assert(fdv);
                result = new VarExp(e.loc, ids.vthis);
                result.type = ids.vthis.type;
                if (ids.fd.hasDualContext)
                {
                    // &__this
                    result = new AddrExp(e.loc, result);
                    result.type = ids.vthis.type.pointerTo();
                }
                while (s != fdv)
                {
                    auto f = s.isFuncDeclaration();
                    AggregateDeclaration ad;
                    if (f && f.hasDualContext)
                    {
                        if (f.hasNestedFrameRefs())
                        {
                            result = new DotVarExp(e.loc, result, f.vthis);
                            result.type = f.vthis.type;
                        }
                        // (*__this)[i]
                        uint i = f.followInstantiationContext(fdv);
                        if (i == 1 && f == ids.fd)
                        {
                            auto ve = e.copy().isVarExp();
                            ve.originalScope = ids.fd;
                            result = ve;
                            return;
                        }
                        result = new PtrExp(e.loc, result);
                        result.type = Type.tvoidptr.sarrayOf(2);
                        auto ie = new IndexExp(e.loc, result, new IntegerExp(i));
                        ie.indexIsInBounds = true; // no runtime bounds checking
                        result = ie;
                        result.type = Type.tvoidptr;
                        s = f.toParentP(fdv);
                        ad = s.isAggregateDeclaration();
                        if (ad)
                            goto Lad;
                        continue;
                    }
                    else if ((ad = s.isThis()) !is null)
                    {
                Lad:
                        while (ad)
                        {
                            assert(ad.vthis);
                            bool i = ad.followInstantiationContext(fdv);
                            auto vthis = i ? ad.vthis2 : ad.vthis;
                            result = new DotVarExp(e.loc, result, vthis);
                            result.type = vthis.type;
                            s = ad.toParentP(fdv);
                            ad = s.isAggregateDeclaration();
                        }
                    }
                    else if (f && f.isNested())
                    {
                        assert(f.vthis);
                        if (f.hasNestedFrameRefs())
                        {
                            result = new DotVarExp(e.loc, result, f.vthis);
                            result.type = f.vthis.type;
                        }
                        s = f.toParent2();
                    }
                    else
                        assert(0);
                    assert(s);
                }
                result = new DotVarExp(e.loc, result, v);
                result.type = v.type;
                //printf("\t==> result = %s, type = %s\n", result.toChars(), result.type.toChars());
                return;
            }
            else if (v && v.nestedrefs.length)
            {
                auto ve = e.copy().isVarExp();
                ve.originalScope = ids.fd;
                result = ve;
                return;
            }

            result = e;
        }

        override void visit(ThisExp e)
        {
            //if (!ids.vthis)
            //    e.error("no `this` when inlining `%s`", ids.parent.toErrMsg());
            if (!ids.vthis)
            {
                result = e;
                return;
            }
            result = new VarExp(e.loc, ids.vthis);
            if (ids.fd.hasDualContext)
            {
                // __this[0]
                result.type = ids.vthis.type;
                auto ie = new IndexExp(e.loc, result, IntegerExp.literal!0);
                ie.indexIsInBounds = true; // no runtime bounds checking
                result = ie;
                if (e.type.ty == Tstruct)
                {
                    result.type = e.type.pointerTo();
                    result = new PtrExp(e.loc, result);
                }
            }
            result.type = e.type;
        }

        override void visit(SuperExp e)
        {
            if (!ids.vthis)
            {
                result = e;
                return;
            }
            result = new VarExp(e.loc, ids.vthis);
            if (ids.fd.hasDualContext)
            {
                // __this[0]
                result.type = ids.vthis.type;
                auto ie = new IndexExp(e.loc, result, IntegerExp.literal!0);
                ie.indexIsInBounds = true; // no runtime bounds checking
                result = ie;
            }
            result.type = e.type;
        }

        override void visit(DeclarationExp e)
        {
            //printf("DeclarationExp.doInlineAs!%s(%s)\n", Result.stringof.ptr, e.toChars());
            if (auto vd = e.declaration.isVarDeclaration())
            {
                version (none)
                {
                    // Need to figure this out before inlining can work for tuples
                    if (auto tup = vd.toAlias().isTupleDeclaration())
                    {
                        tup.foreachVar((s) { s; });
                        result = st.objects.length;
                        return;
                    }
                }

                if (vd.isStatic() || (vd.storage_class & STC.manifest))
                    return;

                bool varIsNRVO = ids.fd && (ids.fd.isNRVO && vd == ids.fd.nrvo_var || vd.nrvo);

                if (ids.eret && varIsNRVO)
                {
                    if (vd._init && !vd._init.isVoidInitializer())
                    {
                        result = vd._init.initializerToExpression(null, null, global.errorSink);
                        assert(result);
                        result = doInlineAs!Expression(result, ids);
                    }
                    else
                        result = IntegerExp.literal!0;
                    return;
                }

                auto vto = new VarDeclaration(vd.loc, vd.type, vd.ident, vd._init);
                memcpy(cast(void*)vto, cast(void*)vd, __traits(classInstanceSize, VarDeclaration));
                vto.parent = ids.parent;
                vto.csym = null;
                vto.nrvo = ids.propagateNRVO && varIsNRVO;

                ids.from.push(vd);
                ids.to.push(vto);

                if (vd._init)
                {
                    if (vd._init.isVoidInitializer())
                    {
                        vto._init = new VoidInitializer(vd._init.loc);
                    }
                    else
                    {
                        auto ei = vd._init.initializerToExpression(null, null, global.errorSink);
                        assert(ei);
                        vto._init = new ExpInitializer(ei.loc, doInlineAs!Expression(ei, ids));
                    }
                }
                if (vd.edtor)
                {
                    vto.edtor = doInlineAs!Expression(vd.edtor, ids);
                }
                auto de = e.copy().isDeclarationExp();
                de.declaration = vto;
                result = de;
                return;
            }

            // Prevent the copy of the aggregates allowed in inlineable funcs
            if (isInlinableNestedAggregate(e))
                return;

            /* This needs work, like DeclarationExp.toElem(), if we are
             * to handle TemplateMixin's. For now, we just don't inline them.
             */
            visit(cast(Expression)e);
        }

        override void visit(TypeidExp e)
        {
            //printf("TypeidExp.doInlineAs!%s(): %s\n", Result.stringof.ptr, e.toChars());
            auto te = e.copy().isTypeidExp();
            if (auto ex = isExpression(te.obj))
            {
                te.obj = doInlineAs!Expression(ex, ids);
            }
            else
                assert(isType(te.obj));
            result = te;
        }

        override void visit(NewExp e)
        {
            //printf("NewExp.doInlineAs!%s(): %s\n", Result.stringof.ptr, e.toChars());
            auto ne = e.copy().isNewExp();
            auto lowering = ne.lowering;
            if (lowering)
                if (auto ce = lowering.isCallExp())
                    if (ce.f.ident == Id._d_newarrayT ||
                        ce.f.ident == Id._d_newarraymTX ||
                        ce.f.ident == Id._d_aaNew)
                    {
                        ne.lowering = doInlineAs!Expression(lowering, ids);
                        goto LhasLowering;
                    }

            ne.placement = doInlineAs!Expression(e.placement, ids);
            ne.thisexp = doInlineAs!Expression(e.thisexp, ids);
            ne.argprefix = doInlineAs!Expression(e.argprefix, ids);
            ne.arguments = arrayExpressionDoInline(e.arguments);

        LhasLowering:
            result = ne;

            semanticTypeInfo(null, e.type);
        }

        override void visit(UnaExp e)
        {
            auto ue = cast(UnaExp)e.copy();
            ue.e1 = doInlineAs!Expression(e.e1, ids);
            result = ue;
        }

        override void visit(CastExp e)
        {
            auto ce = cast(CastExp)e.copy();
            ce.lowering = doInlineAs!Expression(ce.lowering, ids);
            ce.e1 = doInlineAs!Expression(e.e1, ids);
            result = ce;
        }

        override void visit(AssertExp e)
        {
            auto ae = e.copy().isAssertExp();
            ae.e1 = doInlineAs!Expression(e.e1, ids);
            ae.msg = doInlineAs!Expression(e.msg, ids);
            result = ae;
        }

        override void visit(CatExp e)
        {
            auto ce = e.copy().isCatExp();
            ce.lowering = doInlineAs!Expression(ce.lowering, ids);
            ce.e1 = doInlineAs!Expression(e.e1, ids);
            ce.e2 = doInlineAs!Expression(e.e2, ids);
            result = ce;
        }

        override void visit(CatAssignExp e)
        {
            auto cae = cast(CatAssignExp) e.copy();
            cae.lowering = doInlineAs!Expression(cae.lowering, ids);
            cae.e1 = doInlineAs!Expression(e.e1, ids);
            cae.e2 = doInlineAs!Expression(e.e2, ids);
            result = cae;
        }

        override void visit(BinExp e)
        {
            auto be = cast(BinExp)e.copy();
            be.e1 = doInlineAs!Expression(e.e1, ids);
            be.e2 = doInlineAs!Expression(e.e2, ids);
            result = be;
        }

        override void visit(CallExp e)
        {
            auto ce = e.copy().isCallExp();
            ce.e1 = doInlineAs!Expression(e.e1, ids);
            ce.arguments = arrayExpressionDoInline(e.arguments);
            result = ce;
        }

        override void visit(AssignExp e)
        {
            visit(cast(BinExp)e);
        }

        override void visit(ConstructExp e)
        {
            auto ce = cast(ConstructExp)e.copy();
            ce.lowering = doInlineAs!Expression(ce.lowering, ids);
            ce.e1 = doInlineAs!Expression(e.e1, ids);
            ce.e2 = doInlineAs!Expression(e.e2, ids);
            result = ce;
        }

        override void visit(LoweredAssignExp e)
        {
            result = doInlineAs!Expression(e.lowering, ids);
        }

        override void visit(EqualExp e)
        {
            auto ee = cast(EqualExp)e.copy();
            ee.lowering = doInlineAs!Expression(ee.lowering, ids);
            ee.e1 = doInlineAs!Expression(e.e1, ids);
            ee.e2 = doInlineAs!Expression(e.e2, ids);

            result = ee;

            Type t1 = e.e1.type.toBasetype();
            if (t1.isStaticOrDynamicArray())
            {
                Type t = t1.nextOf().toBasetype();
                while (t.toBasetype().nextOf())
                    t = t.nextOf().toBasetype();
                if (t.ty == Tstruct)
                    semanticTypeInfo(null, t);
            }
            else if (t1.ty == Taarray)
            {
                semanticTypeInfo(null, t1);
            }
        }

        override void visit(IndexExp e)
        {
            auto are = e.copy().isIndexExp();
            are.e1 = doInlineAs!Expression(e.e1, ids);
            if (e.lengthVar)
            {
                //printf("lengthVar\n");
                auto vd = e.lengthVar;
                auto vto = new VarDeclaration(vd.loc, vd.type, vd.ident, vd._init);
                memcpy(cast(void*)vto, cast(void*)vd, __traits(classInstanceSize, VarDeclaration));
                vto.parent = ids.parent;
                vto.csym = null;

                ids.from.push(vd);
                ids.to.push(vto);

                if (vd._init && !vd._init.isVoidInitializer())
                {
                    auto ie = vd._init.isExpInitializer();
                    assert(ie);
                    vto._init = new ExpInitializer(ie.loc, doInlineAs!Expression(ie.exp, ids));
                }
                are.lengthVar = vto;
            }
            are.e2 = doInlineAs!Expression(e.e2, ids);
            result = are;
        }

        override void visit(SliceExp e)
        {
            auto are = e.copy().isSliceExp();
            are.e1 = doInlineAs!Expression(e.e1, ids);
            if (e.lengthVar)
            {
                //printf("lengthVar\n");
                auto vd = e.lengthVar;
                auto vto = new VarDeclaration(vd.loc, vd.type, vd.ident, vd._init);
                memcpy(cast(void*)vto, cast(void*)vd, __traits(classInstanceSize, VarDeclaration));
                vto.parent = ids.parent;
                vto.csym = null;

                ids.from.push(vd);
                ids.to.push(vto);

                if (vd._init && !vd._init.isVoidInitializer())
                {
                    auto ie = vd._init.isExpInitializer();
                    assert(ie);
                    vto._init = new ExpInitializer(ie.loc, doInlineAs!Expression(ie.exp, ids));
                }

                are.lengthVar = vto;
            }
            are.lwr = doInlineAs!Expression(e.lwr, ids);
            are.upr = doInlineAs!Expression(e.upr, ids);
            result = are;
        }

        override void visit(TupleExp e)
        {
            auto ce = e.copy().isTupleExp();
            ce.e0 = doInlineAs!Expression(e.e0, ids);
            ce.exps = arrayExpressionDoInline(e.exps);
            result = ce;
        }

        override void visit(ArrayLiteralExp e)
        {
            auto ce = e.copy().isArrayLiteralExp();
            ce.basis = doInlineAs!Expression(e.basis, ids);
            ce.elements = arrayExpressionDoInline(e.elements);
            result = ce;

            semanticTypeInfo(null, e.type);
        }

        override void visit(AssocArrayLiteralExp e)
        {
            auto ce = e.copy().isAssocArrayLiteralExp();
            ce.keys = arrayExpressionDoInline(e.keys);
            ce.values = arrayExpressionDoInline(e.values);
            ce.lowering = doInlineAs!Expression(e.lowering, ids);
            result = ce;

            semanticTypeInfo(null, e.type);
        }

        override void visit(StructLiteralExp e)
        {
            if (e.inlinecopy)
            {
                result = e.inlinecopy;
                return;
            }
            auto ce = e.copy().isStructLiteralExp();
            e.inlinecopy = ce;
            ce.elements = arrayExpressionDoInline(e.elements);
            e.inlinecopy = null;
            result = ce;
        }

        override void visit(ArrayExp e)
        {
            assert(0); // this should have been lowered to something else
        }

        override void visit(CondExp e)
        {
            auto ce = e.copy().isCondExp();
            ce.econd = doInlineAs!Expression(e.econd, ids);
            ce.e1 = doInlineAs!Expression(e.e1, ids);
            ce.e2 = doInlineAs!Expression(e.e2, ids);
            result = ce;
        }
    }
}

/// ditto
private Result doInlineAs(Result)(Statement s, InlineDoState ids)
{
    if (!s)
        return null;

    scope DoInlineAs!Result v = new DoInlineAs!Result(ids);
    s.accept(v);
    return v.result;
}

/// ditto
private Result doInlineAs(Result)(Expression e, InlineDoState ids)
{
    if (!e)
        return null;

    scope DoInlineAs!Result v = new DoInlineAs!Result(ids);
    e.accept(v);
    return v.result;
}

/***********************************************************
 * Walk the trees, looking for functions to inline.
 * Inline any that can be.
 */
private extern (C++) final class InlineScanVisitor : Visitor
{
    alias visit = Visitor.visit;

public:
    FuncDeclaration parent;     // function being scanned
    PASS pass;
    ErrorSink eSink;

    // As the visit method cannot return a value, these variables
    // are used to pass the result from 'visit' back to 'inlineScan'
    Statement sresult;
    Expression eresult;
    bool again;

    extern (D) this(FuncDeclaration parent, PASS pass, ErrorSink eSink) scope @safe
    {
        this.parent = parent;
        this.pass = pass;
        this.eSink = eSink;
    }

    void reset()
    {
        sresult = null;
        eresult = null;
        again = false;
    }

    override void visit(Statement s)
    {
    }

    override void visit(ExpStatement s)
    {
        static if (LOG)
        {
            printf("ExpStatement.inlineScan(%s)\n", toChars(s));
        }
        if (!s.exp)
            return;

        Statement inlineScanExpAsStatement(ref Expression exp)
        {
            /* If there's a EXP.call at the top, then it may fail to inline
             * as an Expression. Try to inline as a Statement instead.
             */
            if (auto ce = exp.isCallExp())
            {
                visitCallExp(ce, null, true, false);
                if (eresult)
                    exp = eresult;
                auto s = sresult;
                sresult = null;
                eresult = null;
                return s;
            }

            /* Inline NRVO of the form `S s = f()` as statements.
             */
            if (isEligibleForRVO(exp))
            {
                auto ce  = exp.isConstructExp();
                auto ce2 = ce && !ce.lowering ? ce.e2.isCallExp() : null;

                if (ce2)
                {
                    inlineScan(ce.e1);
                    visitCallExp(ce2, ce.e1, true, false);
                    if (eresult)
                        exp = eresult;
                    auto s = sresult;
                    sresult = null;
                    eresult = null;
                    return s;
                }
            }

            /* Expression in initializers can be converted to statements,
             * as long as no destructors are in play.
             */
            if (auto de = exp.isDeclarationExp())
            {
                auto vd = de.declaration.isVarDeclaration();
                auto ei = vd && vd._init ? vd._init.isExpInitializer() : null;

                if (ei && !vd.needsScopeDtor())
                {
                    auto si = inlineScanExpAsStatement(ei.exp);

                    if (!si)
                        return null;

                    auto vi = new VoidInitializer(ei.loc);
                    vi.type = vd.type;
                    vd._init = vi;

                    auto stmt = Statements(new ExpStatement(de.loc, de), si);
                    return new CompoundStatement(exp.loc, stmt.move());
                }
            }

            /* If there's a CondExp or CommaExp at the top, then its
             * sub-expressions may be inlined as statements.
             */
            if (auto e = exp.isCondExp())
            {
                inlineScan(e.econd);
                auto s1 = inlineScanExpAsStatement(e.e1);
                auto s2 = inlineScanExpAsStatement(e.e2);
                if (!s1 && !s2)
                    return null;
                auto ifbody   = !s1 ? new ExpStatement(e.e1.loc, e.e1) : s1;
                auto elsebody = !s2 ? new ExpStatement(e.e2.loc, e.e2) : s2;
                return new IfStatement(exp.loc, null, e.econd, ifbody, elsebody, exp.loc);
            }
            if (auto e = exp.isCommaExp())
            {
                /* If expression declares temporaries which have to be destructed
                 * at the end of the scope then it is better handled as an expression.
                 */
                if (expNeedsDtor(e.e1))
                {
                    inlineScan(exp);
                    return null;
                }

                auto s1 = inlineScanExpAsStatement(e.e1);
                auto s2 = inlineScanExpAsStatement(e.e2);
                if (!s1 && !s2)
                    return null;
                auto a = Statements(!s1 ? new ExpStatement(e.e1.loc, e.e1) : s1,
                                    !s2 ? new ExpStatement(e.e2.loc, e.e2) : s2);
                return new CompoundStatement(exp.loc, a.move());
            }

            // inline as an expression
            inlineScan(exp);
            return null;
        }

        sresult = inlineScanExpAsStatement(s.exp);
    }

    override void visit(CompoundStatement s)
    {
        foreach (i; 0 .. s.statements.length)
        {
            inlineScan(s.statements[i]);
        }
    }

    override void visit(UnrolledLoopStatement s)
    {
        foreach (i; 0 .. s.statements.length)
        {
            inlineScan(s.statements[i]);
        }
    }

    override void visit(ScopeStatement s)
    {
        inlineScan(s.statement);
    }

    override void visit(WhileStatement s)
    {
        inlineScan(s.condition);
        inlineScan(s._body);
    }

    override void visit(DoStatement s)
    {
        inlineScan(s._body);
        inlineScan(s.condition);
    }

    override void visit(ForStatement s)
    {
        inlineScan(s._init);
        inlineScan(s.condition);
        inlineScan(s.increment);
        inlineScan(s._body);
    }

    override void visit(ForeachStatement s)
    {
        inlineScan(s.aggr);
        inlineScan(s._body);
    }

    override void visit(ForeachRangeStatement s)
    {
        inlineScan(s.lwr);
        inlineScan(s.upr);
        inlineScan(s._body);
    }

    override void visit(IfStatement s)
    {
        inlineScan(s.condition);
        inlineScan(s.ifbody);
        inlineScan(s.elsebody);
    }

    override void visit(SwitchStatement s)
    {
        //printf("SwitchStatement.inlineScan()\n");
        inlineScan(s.condition);
        inlineScan(s._body);
        Statement sdefault = s.sdefault;
        inlineScan(sdefault);
        s.sdefault = cast(DefaultStatement)sdefault;
        if (s.cases)
        {
            foreach (i; 0 .. s.cases.length)
            {
                Statement scase = (*s.cases)[i];
                inlineScan(scase);
                (*s.cases)[i] = cast(CaseStatement)scase;
            }
        }
    }

    override void visit(CaseStatement s)
    {
        //printf("CaseStatement.inlineScan()\n");
        inlineScan(s.exp);
        inlineScan(s.statement);
    }

    override void visit(DefaultStatement s)
    {
        inlineScan(s.statement);
    }

    override void visit(ReturnStatement s)
    {
        //printf("ReturnStatement.inlineScan()\n");

        if (!s.exp)
            return;

        scope auto scanReturnValue = (ref Expression leaf)
        {
            if (auto ce = leaf.isCallExp())
                visitCallExp(ce, null, false, true);
            else
                inlineScan(leaf);

            if (eresult)
            {
                leaf = eresult;
                eresult = null;
            }
        };

        scope auto scanSideEffect = (ref Expression leaf)
        {
            inlineScan(leaf);
        };

        s.exp.foreachBranch(scanReturnValue, scanSideEffect);
    }

    override void visit(SynchronizedStatement s)
    {
        inlineScan(s.exp);
        inlineScan(s._body);
    }

    override void visit(WithStatement s)
    {
        if (s.wthis && s.wthis._init)
        {
            if (auto ie = s.wthis._init.isExpInitializer())
            {
                inlineScan(ie.exp);
            }
        }
        inlineScan(s._body);
    }

    override void visit(TryCatchStatement s)
    {
        inlineScan(s._body);
        if (s.catches)
        {
            foreach (c; *s.catches)
            {
                inlineScan(c.handler);
            }
        }
    }

    override void visit(TryFinallyStatement s)
    {
        inlineScan(s._body);
        inlineScan(s.finalbody);
    }

    override void visit(ThrowStatement s)
    {
        inlineScan(s.exp);
    }

    override void visit(LabelStatement s)
    {
        inlineScan(s.statement);
    }

    /********************************
     * Scan Statement s for inlining opportunities,
     * and if found replace s with an inlined one.
     * Params:
     *  s = Statement to be scanned and updated
     */
    void inlineScan(ref Statement s)
    {
        if (!s)
            return;
        assert(sresult is null);
        s.accept(this);
        if (sresult)
        {
            s = sresult;
            sresult = null;
        }
    }

    /* -------------------------- */
    void arrayInlineScan(Expressions* arguments)
    {
        if (arguments)
        {
            foreach (i; 0 .. arguments.length)
            {
                inlineScan((*arguments)[i]);
            }
        }
    }

    override void visit(Expression e)
    {
    }

    override void visit(DeclarationExp e)
    {
        if (VarDeclaration vd = e.declaration.isVarDeclaration())
        {
            if (TupleDeclaration td = vd.toAlias().isTupleDeclaration())
            {
                foreach (o; *td.objects)
                {
                    if (auto te = o.isExpression())
                    {
                        inlineScan(te);
                    }
                }
            }
            else if (vd._init)
            {
                if (ExpInitializer ie = vd._init.isExpInitializer())
                {
                    inlineScan(ie.exp);
                }
            }
        }
    }

    override void visit(UnaExp e)
    {
        inlineScan(e.e1);
    }

    override void visit(CastExp e)
    {
        if (auto lowering = e.lowering)
        {
            inlineScan(lowering);
        }
        else
        {
            inlineScan(e.e1);
        }
    }

    override void visit(AssertExp e)
    {
        inlineScan(e.e1);
        inlineScan(e.msg);
    }

    override void visit(CatExp e)
    {
        if (auto lowering = e.lowering)
        {
            inlineScan(lowering);
            return;
        }

        inlineScan(e.e1);
        inlineScan(e.e2);
    }

    override void visit(CatAssignExp e)
    {
        if (auto lowering = e.lowering)
            inlineScan(lowering);
        else
            visit(cast(BinExp) e);
    }

    override void visit(BinExp e)
    {
        inlineScan(e.e1);
        inlineScan(e.e2);
    }

    override void visit(EqualExp e)
    {
        if (auto lowering = e.lowering)
        {
            inlineScan(lowering);
        }
        else
        {
            visit(cast(BinExp)e);
        }
    }

    override void visit(AssignExp e)
    {
        inlineScan(e.e1); // LHS

        static bool hasCallExp(Expression e)
        {
            bool found;
            e.foreachBranch((ref Expression e)
            {
                found = found || e.isCallExp();
            });
            return found;
        }

        // Look for NRVO and emplace the return value into LHS directly
        // when expanding the function call on RHS.
        if (isEligibleForRVO(e) && hasCallExp(e.e2))
        {
            /* Transform
             *   S s = b ? s1 : f1();
             * to
             *   b ? (s = s1) : (s = f2());
             *
             * Do inlining on (s = f2()).
             */
            scope auto scanInitializer = (ref Expression leaf)
            {
                if (auto ce = leaf.isCallExp())
                    visitCallExp(ce, e.e1, false, false);
                else
                    inlineScan(leaf);

                if (eresult)
                {
                    // printf("call with nrvo: %s ==> %s\n", e.toChars(), eresult.toChars());
                    leaf = eresult;
                    eresult = null;
                }
                else
                {
                    auto ae = cast(AssignExp)e.copy();
                    ae.e2 = leaf;
                    leaf = ae;
                }
            };

            scope auto scanSideEffect = (ref Expression leaf)
            {
                inlineScan(leaf);
            };

            e.e2.foreachBranch(scanInitializer, scanSideEffect);
            eresult = e.e2;
            return;
        }

        inlineScan(e.e2); // RHS if not construction
    }

    override void visit(ConstructExp e)
    {
        if (auto lowering = e.lowering)
            inlineScan(lowering);
        else
            visit(cast(AssignExp) e);
    }

    override void visit(LoweredAssignExp e)
    {
        inlineScan(e.lowering);
    }

    override void visit(CallExp e)
    {
        //printf("CallExp.inlineScan() %s\n", e.toChars());
        visitCallExp(e, null, false, false);
    }

    /**************************************
     * Check function call to see if can be inlined,
     * and then inline it if it can.
     * Params:
     *  e = the function call
     *  eret = if !null, then this is the lvalue of the nrvo function result
     *  asStatements = if inline as statements rather than as an Expression
     *  propagateNRVO = if the parent function returns the result immediately,
     *      so NRVO variables have to be preserved in the parent
     * Returns:
     *  this.eresult if asStatements == false
     *  this.sresult if asStatements == true
     */
    void visitCallExp(CallExp e, Expression eret, bool asStatements, bool propagateNRVO)
    {
        inlineScan(e.e1);
        arrayInlineScan(e.arguments);

        void inlineFd(FuncDeclaration fd, Expression explicitThis)
        {
            /* If the arguments generate temporaries that need destruction, the destruction
             * must be done after the function body is executed.
             * The easiest way to accomplish that is to do the inlining as an Expression.
             * https://issues.dlang.org/show_bug.cgi?id=16652
             */
            bool asStates = asStatements;
            if (asStates)
            {
                if (fd.semanticRun == pass && fd.inlineStatusExp == ILS.yes)
                    asStates = false;           // inline as expressions
                                                // so no need to recompute argumentsNeedDtors()
                else if (argumentsNeedDtors(e.arguments))
                    asStates = false;
            }

            bool hasThis;
            if (explicitThis)
            {
                /* If ethis is explicitly given by a DotVarExp, fd can be inlined
                 * as long as it does not require another `this` pointer.
                 * Inlining the case where one pointer can be accessed from another
                 * is not implemented yet.
                 */
                hasThis = !fd.isNested();
            }
            else
            {
                /* Otherwise, `this` pointer is captured from parent. Only allow
                 * immediate nested functions to reference `this` pointer.
                 */
                hasThis = parent == fd.toParent2();
            }

            if (canInline(fd, hasThis, asStates, pass, eSink))
            {
                expandInline(e, fd, parent, eret, explicitThis, asStates, propagateNRVO,
                             eresult, sresult, again);
                if (asStatements && eresult)
                {
                    sresult = new ExpStatement(eresult.loc, eresult);
                    eresult = null;
                }
            }
        }

        FuncDeclaration resolveCallTarget(Expression e, out Expression explicitThis)
        {
            /* Peel exactly one layer of (*fptr)() or (*&f)().
             */
            if (auto pe = e.isPtrExp())
            {
                if (pe.e1.isVarExp() || pe.e1.isFuncExp())
                    e = pe.e1;
                else if (auto se = pe.e1.isSymOffExp())
                    return se.var.isFuncDeclaration();
                else
                    return null;
            }

            /* Pattern match various ASTs looking for indirect function calls, delegate calls,
             * function literal calls, delegate literal calls, and dot member calls.
             * If so, and that is only assigned its _init.
             * If so, do 'copy propagation' of the _init value and try to inline it.
             */
            if (auto ve = e.isVarExp())
            {
                if (FuncDeclaration fd = ve.var.isFuncDeclaration())
                    return fd;

                auto v = ve.var.isVarDeclaration();
                if (!v || !v._init || !onlyOneAssign(v, parent))
                    return null;

                //printf("init: %s\n", v._init.toChars());
                auto ei = v._init.isExpInitializer();
                if (!ei || (ei.exp.op != EXP.blit && ei.exp.op != EXP.construct))
                    return null;

                Expression e2 = (cast(AssignExp)ei.exp).e2;
                if (auto se = e2.isSymOffExp())
                {
                    // function pointer call
                    return se.var.isFuncDeclaration();
                }
                else if (auto fe = e2.isFuncExp())
                {
                    // function/delegate literal call
                    return fe.fd;
                }
                else if (auto de = e2.isDelegateExp())
                {
                    if (auto ve2 = de.e1.isVarExp())
                    {
                        return ve2.var.isFuncDeclaration();
                    }
                }
            }
            else if (auto dve = e.isDotVarExp())
            {
                if (dve.e1.op == EXP.call && dve.e1.type.toBasetype().ty == Tstruct)
                {
                    /* To create ethis, we'll need to take the address
                     * of dve.e1, but this won't work if dve.e1 is
                     * a function call.
                     */
                    return null;
                }

                if (asStatements && expNeedsDtor(dve.e1))
                {
                    /* If inlining as statements, temporaries in dve.e1
                     * will be destructed immediately, possibly rendering
                     * whatever referenced by explicitThis invalid.
                     */
                    return null;
                }

                explicitThis = dve.e1;
                return dve.var.isFuncDeclaration();
            }
            else if (auto fe = e.isFuncExp())
            {
                return fe.fd;
            }

            return null;
        }

        //printf("visitCallExp() %s\n", e.toChars());
        Expression explicitThis;
        FuncDeclaration fd = resolveCallTarget(e.e1, explicitThis);

        if (!fd || fd == parent)
            return;

        inlineFd(fd, explicitThis);

        if (global.params.v.verbose && (eresult || sresult))
        {
            auto eSink = global.errorSink;
            eSink.message(Loc.init, "inlined   %s =>\n          %s", fd.toPrettyChars(), parent.toPrettyChars());
        }

        if (eresult && eresult.type.ty != Tnoreturn && e.type.ty != Tvoid)
        {
            Expression ex = eresult;
            while (ex.op == EXP.comma)
            {
                ex.type = e.type;
                ex = ex.isCommaExp().e2;
            }
            ex.type = e.type;
        }
    }

    override void visit(SliceExp e)
    {
        inlineScan(e.e1);
        inlineScan(e.lwr);
        inlineScan(e.upr);
    }

    override void visit(TupleExp e)
    {
        //printf("TupleExp.inlineScan()\n");
        inlineScan(e.e0);
        arrayInlineScan(e.exps);
    }

    override void visit(ArrayLiteralExp e)
    {
        //printf("ArrayLiteralExp.inlineScan()\n");
        inlineScan(e.basis);
        arrayInlineScan(e.elements);
    }

    override void visit(AssocArrayLiteralExp e)
    {
        //printf("AssocArrayLiteralExp.inlineScan()\n");
        arrayInlineScan(e.keys);
        arrayInlineScan(e.values);
    }

    override void visit(StructLiteralExp e)
    {
        //printf("StructLiteralExp.inlineScan()\n");
        if (e.stageflags & StructLiteralExp.StageFlags.inlineScan)
            return;
        const old = e.stageflags;
        e.stageflags |= StructLiteralExp.StageFlags.inlineScan;
        arrayInlineScan(e.elements);
        e.stageflags = old;
    }

    override void visit(ArrayExp e)
    {
        //printf("ArrayExp.inlineScan()\n");
        inlineScan(e.e1);
        arrayInlineScan(e.arguments);
    }

    override void visit(CondExp e)
    {
        inlineScan(e.econd);
        inlineScan(e.e1);
        inlineScan(e.e2);
    }

    /********************************
     * Scan Expression e for inlining opportunities,
     * and if found replace e with an inlined one.
     * Params:
     *  e = Expression to be scanned and updated
     */
    void inlineScan(ref Expression e)
    {
        if (!e)
            return;
        assert(eresult is null);
        e.accept(this);
        if (eresult)
        {
            e = eresult;
            eresult = null;
        }
    }
}

/***********************************************************
 * Walk the trees, looking for functions to inline.
 * Inline any that can be.
 */
private extern (C++) final class InlineScanVisitorDsymbol : Visitor
{
    alias visit = Visitor.visit;

public:
    PASS pass;
    ErrorSink eSink;

    extern (D) this(PASS pass, ErrorSink eSink) scope @safe
    {
        this.pass = pass;
        this.eSink = eSink;
    }

    /*************************************
     * Look for function inlining possibilities.
     */
    override void visit(Dsymbol d)
    {
        // Most Dsymbols aren't functions
    }

    override void visit(FuncDeclaration fd)
    {
        static if (LOG)
        {
            printf("FuncDeclaration.inlineScan('%s')\n", fd.toPrettyChars());
        }

        if (!fd.fbody || fd.isNaked || fd.skipCodegen)
            return;

        if (fd.semanticRun < PASS.semantic3done)
            return;

        if (fd.semanticRun == pass && fd.inlineScanned)
            return;

        if (fd.isUnitTestDeclaration() && !global.params.useUnitTests)
            return;

        if (!fd.hasAlwaysInlines && pass == PASS.inlinePragma)
            return;

        if (fd.semanticRun != pass)
        {
            fd.inlineStatusExp = ILS.uninitialized;
            fd.inlineStatusStmt = ILS.uninitialized;
        }

        fd.inlineScanned = true;
        fd.semanticRun = pass;

        import dmd.timetrace;
        timeTraceBeginEvent(TimeTraceEventType.inlineFunction);
        scope (exit) timeTraceEndEvent(TimeTraceEventType.inlineFunction, fd);

        scope InlineScanVisitor v = new InlineScanVisitor(fd, pass, eSink);

        do
        {
            fd.inlineNest++;
            v.reset();
            v.inlineScan(fd.fbody);
            fd.inlineNest--;
        } while (v.again);

        if (fd.localsymtab)
        {
            // Sort by name: table order follows Identifier addresses,
            // and inline decisions are order-dependent
            Dsymbols symbols;
            symbols.reserve(fd.localsymtab.length);
            foreach (keyValue; fd.localsymtab.tab.asRange)
                symbols.push(keyValue.value);

            static int compare(const Dsymbol* a, const Dsymbol* b)
            {
                return strcmp(a.ident.toChars(), b.ident.toChars());
            }
            symbols.sort!compare();

            foreach (s; symbols)
                s.accept(this);
        }
    }

    override void visit(AttribDeclaration d)
    {
        if (Dsymbols* decls = d.include(null))
        {
            foreach (i; 0 .. decls.length)
            {
                Dsymbol s = (*decls)[i];
                //printf("AttribDeclaration.inlineScan %s\n", s.toChars());
                s.accept(this);
            }
        }
    }

    override void visit(AggregateDeclaration ad)
    {
        //printf("AggregateDeclaration.inlineScan(%s)\n", toChars());
        if (ad.members)
        {
            foreach (i; 0 .. ad.members.length)
            {
                Dsymbol s = (*ad.members)[i];
                //printf("inline scan aggregate symbol '%s'\n", s.toChars());
                s.accept(this);
            }
        }
    }

    override void visit(TemplateInstance ti)
    {
        static if (LOG)
        {
            printf("TemplateInstance.inlineScan('%s')\n", ti.toChars());
        }
        if (!ti.errors && ti.members)
        {
            foreach (i; 0 .. ti.members.length)
            {
                Dsymbol s = (*ti.members)[i];
                s.accept(this);
            }
        }
    }
}

/***********************************************************
 * Scan function implementations in Module m looking for functions that can be inlined,
 * and inline them in situ.
 *
 * Params:
 *    m = module to scan
 *    pass = the current pass (inline1 or inline2)
 *    eSink = where to report errors
 */
private void inlineScanModule(Module m, PASS pass, ErrorSink eSink)
{
    assert(pass == PASS.inlinePragma || pass == PASS.inlineAll);

    // Note that modules get their own scope, from scratch.
    // This is so regardless of where in the syntax a module
    // gets imported, it is unaffected by context.

    //printf("Module = %p\n", m.sc.scopesym);

    scope v = new InlineScanVisitorDsymbol(pass, eSink);

    foreach (i; 0 .. m.members.length)
    {
        Dsymbol s = (*m.members)[i];
        s.accept(v);
    }

    m.semanticRun = pass;
}

/***********************************************************
 * Test that `fd` can be inlined.
 *
 * Params:
 *  hasThis = `true` if the caller can access the callee's this pointer.
 *  statementsToo = `true` if the function call is placed on ExpStatement.
 *      It means more code-block dependent statements in fd body - ForStatement,
 *      ThrowStatement, etc. can be inlined.
 *  eSink = where to report errors
 *
 * Returns:
 *  true if the function body can be expanded.
 */
private bool canInline(FuncDeclaration fd, bool hasThis, bool statementsToo, PASS pass, ErrorSink eSink)
{
    int cost;

    static if (CANINLINE_LOG)
    {
        printf("FuncDeclaration.canInline(hasThis = %d, statementsToo = %d, '%s')\n",
            hasThis, statementsToo, fd.toPrettyChars());
    }

    if (fd.needThis() && !hasThis)
        return false;

    if (fd.inlineNest)
    {
        static if (CANINLINE_LOG)
        {
            printf("\t1: no, inlineNest = %d, semanticRun = %d\n", fd.inlineNest, fd.semanticRun);
        }
        return false;
    }

    if (fd.semanticRun < PASS.semantic3)
    {
        if (!fd.fbody)
            return false;
        if (!functionSemantic3(fd))
            return false;
        runDeferredSemantic3();
        if (global.errors)
            return false;
        assert(fd.semanticRun >= PASS.semantic3done);
    }

    if (fd.skipCodegen)
        return false;

    // Reset ILS if the decision was made in another pass
    if (fd.semanticRun != pass)
    {
        fd.inlineScanned = false;
        fd.inlineStatusExp = ILS.uninitialized;
        fd.inlineStatusStmt = ILS.uninitialized;
        fd.semanticRun = pass;
    }

    final switch (statementsToo ? fd.inlineStatusStmt : fd.inlineStatusExp)
    {
    case ILS.yes:
        static if (CANINLINE_LOG)
        {
            printf("\t1: yes %s\n", fd.toChars());
        }
        return true;
    case ILS.no:
        static if (CANINLINE_LOG)
        {
            printf("\t1: no %s\n", fd.toChars());
        }
        return false;
    case ILS.uninitialized:
        break;
    }

    final switch (fd.inlining)
    {
    case PINLINE.default_:
        if (pass != PASS.inlineAll)
            return false;
        break;
    case PINLINE.always:
        break;
    case PINLINE.never:
        return false;
    }

    if (fd.type)
    {
        TypeFunction tf = fd.type.isTypeFunction();

        // no variadic parameter lists
        if (tf.parameterList.varargs == VarArg.variadic ||
            tf.parameterList.varargs == VarArg.KRvariadic)
            goto Lno;

        static bool hasDtor(Type t)
        {
            if (auto ts = t.baseElemOf().isTypeStruct())
                if (ts.sym.dtor)
                    return true;
            return false;
        }

        /* Lifetime of structs in static arrays should be managed by
         * runtime hooks, so leave non-POD static arrays alone.
         * https://github.com/dlang/dmd/pull/16145#issuecomment-1932776873
         */
        static bool needsLowering(Type t)
        {
            if (!t.isTypeSArray())
                return false;
            if (auto ts = t.baseElemOf().isTypeStruct())
                return ts.sym.ispod != ThreeState.yes;
            return false;
        }

        /* Don't inline a function that returns non-void, but has
         * no return expression.
         * When inlining as a statement, don't inline when the return
         * value has a destructor, as it doesn't get handled properly.
         */
        if (tf.next.ty != Tvoid &&
            tf.next.ty != Tnoreturn &&
            (!fd.hasReturnExp ||
             hasDtor(tf.next) && statementsToo ||
             needsLowering(tf.next)))
        {
            static if (CANINLINE_LOG)
            {
                printf("\t3: no %s\n", fd.toChars());
            }
            goto Lno;
        }

        /* https://issues.dlang.org/show_bug.cgi?id=14560
         * If fd returns void, all explicit `return;`s
         * must not appear in the expanded result.
         * See also ReturnStatement.doInlineAs!Statement().
         */
    }

    // cannot inline constructor calls because we need to convert:
    //      return;
    // to:
    //      return this;
    // ensure() has magic properties the inliner loses
    // require() has magic properties too
    // see bug 7699
    // no nested references to this frame
    if (!fd.fbody ||
        fd.ident == Id.ensure ||
        (fd.ident == Id.require &&
         fd.toParent().isFuncDeclaration() &&
         fd.toParent().isFuncDeclaration().needThis()) ||
         (fd.isSynchronized() ||
          fd.isImportedSymbol() ||
          fd.hasNestedFrameRefs() ||
          (fd.isVirtual() && !fd.isFinalFunc())))
    {
        static if (CANINLINE_LOG)
        {
            printf("\t4: no %s\n", fd.toChars());
        }
        goto Lno;
    }

    // cannot inline functions as statement if they have multiple
    //  return statements
    if (fd.hasMultipleReturnExp && statementsToo)
    {
        static if (CANINLINE_LOG)
        {
            printf("\t5: no %s\n", fd.toChars());
        }
        goto Lno;
    }

    {
        scope v = new InlineScanVisitorDsymbol(pass, eSink);
        fd.accept(v);
        cost = inlineCostFunction(fd, hasThis);
    }
    static if (CANINLINE_LOG)
    {
        printf("\tcost = %d for %s\n", cost, fd.toChars());
    }

    if (tooCostly(cost))
        goto Lno;
    if (!statementsToo && cost > COST_MAX)
        goto Lno;

    if (statementsToo)
        fd.inlineStatusStmt = ILS.yes;
    else
        fd.inlineStatusExp = ILS.yes;

    static if (CANINLINE_LOG)
    {
        printf("\t2: yes %s\n", fd.toChars());
    }
    return true;

Lno:
    if (fd.inlining == PINLINE.always && pass == PASS.inlinePragma &&
        global.errorSink.useWarnings == DiagnosticReporting.inform)
    {
        eSink.warning(fd.loc, "cannot inline function `%s`", fd.toPrettyChars());
    }

    if (statementsToo)
        fd.inlineStatusStmt = ILS.no;
    else
        fd.inlineStatusExp = ILS.no;

    static if (CANINLINE_LOG)
    {
        printf("\t2: no %s\n", fd.toChars());
    }
    return false;
}

/***********************************************************
 * Expand a function call inline,
 *      ethis.fd(arguments)
 *
 * Params:
 *      e = original CallExp
 *      fd = function to expand
 *      parent = function that the call to fd is being expanded into
 *      eret = if !null then the lvalue of where the nrvo return value goes
 *      asStatements = expand to Statements rather than Expressions
 *      propagateNRVO = preserve NRVO status of variables
 *      eresult = if expanding to an expression, this is where the expression is written to
 *      sresult = if expanding to a statement, this is where the statement is written to
 *      again = if true, then fd can be inline scanned again because there may be
 *           more opportunities for inlining
 */
private void expandInline(CallExp ecall, FuncDeclaration fd, FuncDeclaration parent,
        Expression eret, Expression ethis, bool asStatements, bool propagateNRVO,
        out Expression eresult, out Statement sresult, out bool again)
{
    Loc callLoc = ecall.loc;
    auto tf = fd.type.isTypeFunction();
    static if (LOG || CANINLINE_LOG || EXPANDINLINE_LOG)
        printf("FuncDeclaration.expandInline('%s', %d)\n", fd.toChars(), asStatements);
    static if (EXPANDINLINE_LOG)
    {
        if (eret) printf("\teret = %s\n", eret.toChars());
        if (ethis) printf("\tethis = %s\n", ethis.toChars());
    }

    scope ids = new InlineDoState(fd, parent, propagateNRVO);

    if (fd.isNested())
    {
        if (!parent.inlinedNestedCallees)
            parent.inlinedNestedCallees = new FuncDeclarations();
        parent.inlinedNestedCallees.push(fd);
    }

    if (eret)
        ids.setupNRVO(eret);

    if (ethis)
        ids.setupThis(ethis, ecall.vthis2);

    if (ecall.arguments && ecall.arguments.length)
        ids.setupParams(ecall.arguments, again);

    if (asStatements)
    {
        /* Construct:
         *  { esetup; eparams; fd.fbody; }
         * or:
         *  { esetup; try { eparams; fd.fbody; } finally { vthis.edtor; } }
         */

        auto as = Statements();
        auto asDtor = Statements();
        auto vthis = ids.vthis;

        if (ids.esetup)
            as.push(new ExpStatement(callLoc, ids.esetup));

        auto as2 = &as;
        if (vthis && !vthis.isDataseg())
        {
            if (vthis.needsScopeDtor())
            {
                // same with ExpStatement.scopeCode()
                as2 = &asDtor;
                vthis.storage_class |= STC.nodtor;
            }
        }

        if (ids.eparams)
            as2.push(new ExpStatement(callLoc, ids.eparams));

        fd.inlineNest++;
        Statement s = doInlineAs!Statement(fd.fbody, ids);
        fd.inlineNest--;
        as2.push(s);

        if (as2 != &as)
        {
            as.push(new TryFinallyStatement(callLoc,
                        new CompoundStatement(callLoc, as2.move()),
                        new DtorExpStatement(callLoc, vthis.edtor, vthis)));
        }

        sresult = new ScopeStatement(callLoc, new CompoundStatement(callLoc, as.move()), callLoc);

        static if (EXPANDINLINE_LOG)
            printf("\n[%s] %s expandInline sresult =\n%s\n",
                callLoc.toChars(), fd.toPrettyChars(), toChars(sresult));
    }
    else
    {
        /* Construct:
         *  (esetup, eparams, fd.fbody)
         */

        fd.inlineNest++;
        auto e = doInlineAs!Expression(fd.fbody, ids);
        fd.inlineNest--;

        if (e && e.type.ty != Tvoid && e.type.ty != Tnoreturn)
        {
            if (tf.next.ty == Tvoid)
            {
                // https://issues.dlang.org/show_bug.cgi?id=15210
                e = new CastExp(callLoc, e, Type.tvoid);
                e.type = Type.tvoid;
            }
            else if (tf.isRef)
            {
                // https://issues.dlang.org/show_bug.cgi?id=11322
                import dmd.expressionsem : toLvalue;
                e = e.toLvalue(null, "`ref` return");
            }
        }

        eresult = combineInlineSequence(eresult, ids.esetup);
        eresult = combineInlineSequence(eresult, ids.eparams);
        eresult = combineInlineSequence(eresult, e);

        if (ecall.rvalue || tf.isRvalue)
            eresult.rvalue = true;

        static if (EXPANDINLINE_LOG)
            printf("\n[%s] %s expandInline eresult = %s\n",
                callLoc.toChars(), fd.toPrettyChars(), eresult.toChars());
    }

    // Need to reevaluate whether parent can now be inlined
    // in expressions, as we might have inlined statements
    parent.inlineStatusExp = ILS.uninitialized;
}

/***********************************************************
 * Determine if v is 'head const', meaning
 * that once it is initialized it is not changed
 * again.
 *
 * This is done using a primitive flow analysis.
 *
 * v is head const if v is const or immutable.
 * Otherwise, v is assumed to be head const unless one of the
 * following is true:
 *      1. v is a `ref` or `out` variable
 *      2. v is a parameter and fd is a variadic function
 *      3. v is assigned to again
 *      4. the address of v is taken
 *      5. v is referred to by a function nested within fd
 *      6. v is ever assigned to a `ref` or `out` variable
 *      7. v is ever passed to another function as `ref` or `out`
 *
 * Params:
 *      v       variable to check
 *      fd      function that v is local to
 * Returns:
 *      true if v's initializer is the only value assigned to v
 */
private bool onlyOneAssign(VarDeclaration v, FuncDeclaration fd) @safe
{
    if (!v.type.isMutable())
        return true;            // currently the only case handled atm
    return false;
}

/************************************************************
 * See if arguments to a function are creating temporaries that
 * will need destruction after the function is executed.
 * Params:
 *      arguments = arguments to function
 * Returns:
 *      true if temporaries need destruction
 */

private bool argumentsNeedDtors(Expressions* arguments)
{
    if (arguments)
    {
        foreach (arg; *arguments)
        {
            if (expNeedsDtor(arg))
                return true;
        }
    }
    return false;
}

/************************************************************
 * See if expression is creating temporaries that
 * will need destruction at the end of the scope.
 * Params:
 *      exp = expression
 * Returns:
 *      true if temporaries need destruction
 */

private bool expNeedsDtor(Expression exp)
{
    extern (C++) final class NeedsDtor : StoppableVisitor
    {
        alias visit = typeof(super).visit;
        Expression exp;

    public:
        extern (D) this(Expression exp) scope @safe
        {
            this.exp = exp;
        }

        override void visit(Expression)
        {
        }

        override void visit(DeclarationExp de)
        {
            Dsymbol_needsDtor(de.declaration);
        }

        void Dsymbol_needsDtor(Dsymbol s)
        {
            /* This mirrors logic of Dsymbol_toElem() in e2ir.d
             * perhaps they can be combined.
             */

            void symbolDg(Dsymbol s)
            {
                Dsymbol_needsDtor(s);
            }

            if (auto vd = s.isVarDeclaration())
            {
                s = s.toAlias();
                if (s != vd)
                    return Dsymbol_needsDtor(s);
                if (vd.isStatic() || vd.storage_class & (STC.extern_ | STC.gshared | STC.manifest))
                    return;
                if (vd.needsScopeDtor())
                {
                    stop = true;
                }
            }
            else if (auto tm = s.isTemplateMixin())
            {
                tm.members.foreachDsymbol(&symbolDg);
            }
            else if (auto ad = s.isAttribDeclaration())
            {
                ad.include(null).foreachDsymbol(&symbolDg);
            }
            else if (auto td = s.isTupleDeclaration())
            {
                td.foreachVar(&symbolDg);
            }


        }
    }

    scope NeedsDtor ct = new NeedsDtor(exp);
    return walkPostorder(exp, ct);
}

/***********************************************************
 * Dead-code elimination for unreferenced ImportC `inline`/`__forceinline`
 * functions.
 *
 * C expects an unused `inline`/`__forceinline` function definition to produce
 * no standalone code at all. ImportC instead emits every function it parses
 * unconditionally, which breaks linking when such a function calls something
 * that is itself never defined (as happens with some `<windows.h>` inline
 * wrappers). This scans the whole program, once semantic analysis is done,
 * for `inline`/`__forceinline` C functions that turn out to be genuinely
 * unreferenced, and marks them to skip codegen.
 *
 * A candidate counts as referenced only via code outside the candidate set.
 *
 * Params:
 *   modules = every module in the program
 */
public void scanImportCInlineUsage(Modules* modules)
{
    FuncDeclaration[] candidates;
    foreach (fd; FuncDeclaration.importCInlineCandidates)
    {
        if (fd.fbody && fd.inlining == PINLINE.always && fd.isCsymbol())
            candidates ~= fd;
    }
    FuncDeclaration.importCInlineCandidates = null;

    if (!candidates.length)
        return;

    foreach (fd; candidates)
        fd.isImportCInlineCandidate = true;

    FuncDeclaration[] worklist;
    scope v = new ImportCInlineUsageVisitor(&worklist);

    foreach (m; *modules)
        visitDsymbolTree(m, v);

    while (worklist.length)
    {
        FuncDeclaration fd = worklist[$ - 1];
        worklist = worklist[0 .. $ - 1];
        if (fd.fbody)
            fd.fbody.accept(v);
    }

    foreach (fd; candidates)
    {
        if (!fd.importCInlineReferenced)
            fd.skipCodegen = true;
        fd.isImportCInlineCandidate = false;
    }
}

/// Walk a Dsymbol tree, visiting every function body and variable
/// initializer with v, recursing into anything that can hold either.
/// Skips a candidate's own body - see scanImportCInlineUsage.
private void visitDsymbolTree(Dsymbol s, ImportCInlineUsageVisitor v)
{
    if (auto fd = s.isFuncDeclaration())
    {
        if (fd.fbody && !fd.isImportCInlineCandidate)
            fd.fbody.accept(v);
        return;
    }
    if (auto vd = s.isVarDeclaration())
    {
        if (auto ei = vd._init ? vd._init.isExpInitializer() : null)
            ei.exp.accept(v);
        return;
    }
    if (s.isTemplateDeclaration()) // instances are walked as members of their module
        return;
    if (auto ad = s.isAttribDeclaration())
    {
        // Only follow what semantic analysis has expanded; excluded branches and unexpanded bodies
        // were never analysed and may hold null expressions (e.g. an enum member without a value)
        Dsymbols* d = ad.decl;
        switch (ad.dsym)
        {
            case DSYM.conditionalDeclaration:
            case DSYM.staticIfDeclaration:
                auto cd = cast(ConditionalDeclaration) cast(void*) ad;
                d = cd.condition.inc == Include.yes ? cd.decl : cd.condition.inc == Include.no ? cd.elsedecl : null;
                break;
            case DSYM.staticForeachDeclaration:
                auto sfd = cast(StaticForeachDeclaration) cast(void*) ad;
                d = sfd.cached ? sfd.cache : null;
                break;
            default:
                break;
        }
        if (d)
            foreach (s2; *d)
                visitDsymbolTree(s2, v);
        return;
    }
    if (auto sds = s.isScopeDsymbol())
    {
        if (sds.members)
            foreach (s2; *sds.members)
                visitDsymbolTree(s2, v);
        return;
    }
}

private extern (C++) final class ImportCInlineUsageVisitor : SemanticTimeTransitiveVisitor
{
    alias visit = SemanticTimeTransitiveVisitor.visit;

    private FuncDeclaration[]* worklist;

    // extern (D): a pointer to a D dynamic array has no C++ ABI mapping.
    extern (D) this(FuncDeclaration[]* worklist)
    {
        this.worklist = worklist;
    }

    // VarExp/SymOffExp have no dedicated override point in this visitor
    // hierarchy, so this catches them (and everything else) via their
    // common Expression base instead.
    override void visit(Expression e)
    {
        if (auto ve = e.isVarExp())
            mark(ve.var);
        else if (auto se = e.isSymOffExp())
            mark(se.var);
    }

    // A direct call's resolved callee is CallExp.f, set independently of
    // e1 once semantic analysis devirtualizes/resolves the call - e1 alone
    // (what the base Expression traversal above sees) cannot be relied on
    // to find it, so this is checked explicitly.
    override void visit(CallExp ce)
    {
        if (ce.f)
            mark(ce.f);
        super.visit(ce);
    }

    private void mark(Declaration d)
    {
        auto fd = d.isFuncDeclaration();
        if (!fd || fd.importCInlineReferenced)
            return;
        fd.importCInlineReferenced = true;
        if (fd.isImportCInlineCandidate)
            *worklist ~= fd;
    }
}

private alias RefExprDg = void delegate(ref Expression);

private void foreachBranch(ref Expression e, scope RefExprDg valueDg, scope RefExprDg sideDg = null)
{
    if (auto ce = e.isCommaExp())
    {
        if (sideDg)
            sideDg(ce.e1);
        foreachBranch(ce.e2, valueDg, sideDg);
        return;
    }

    if (auto ce = e.isCondExp())
    {
        foreachBranch(ce.e1, valueDg, sideDg);
        foreachBranch(ce.e2, valueDg, sideDg);
        return;
    }

    valueDg(e);
}

private bool isEligibleForRVO(Expression e)
{
    auto ce = e.isConstructExp();

    if (!ce)
        return false;

    if (ce.e2.type.ty != Tstruct && ce.e2.type.ty != Tsarray)
        return false;

    // RVO is not possible on reference init:
    //   ref S s = f();
    if (auto ve = ce.e1.isVarExp())
        if (ve.var.storage_class & (STC.out_ | STC.ref_))
            return false;

    return true;
}
