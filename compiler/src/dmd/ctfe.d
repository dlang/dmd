/**
 * Compile Time Function Execution (CTFE) entry point.
 *
 * Copyright:   Copyright (C) 1999-2026 by The D Language Foundation, All Rights Reserved
 * License:     $(LINK2 https://www.boost.org/LICENSE_1_0.txt, Boost License 1.0)
 * Source:      $(LINK2 https://github.com/dlang/dmd/blob/master/compiler/src/dmd/ctfe.d, _ctfe.d)
 * Documentation:  https://dlang.org/phobos/dmd_ctfe.html
 * Coverage:    https://codecov.io/gh/dlang/dmd/src/master/compiler/src/dmd/ctfe.d
 */

module dmd.ctfe;

import dmd.arraytypes;
import dmd.expression;
import dmd.expressionsem : expandTuples;
import dmd.mtype;
import dmd.tokens;

/**
 * The engine that runs CTFE, set by `dmd.dinterpret`.
 * It gets an expression and returns the resulting literal, or an `ErrorExp`.
 */
__gshared Expression delegate(Expression e) ctfeInterpreter;

/// Evaluate `e` at compile time
Expression ctfeInterpret(Expression e)
{
    return ctfeInterpreter(e);
}

/* Run CTFE on the expression, but allow the expression to be a TypeExp
 *  or a tuple containing a TypeExp. (This is required by pragma(msg)).
 */
Expression ctfeInterpretForPragmaMsg(Expression e)
{
    if (e.op == EXP.error || e.op == EXP.type)
        return e;

    // It's also OK for it to be a function declaration (happens only with
    // __traits(getOverloads))
    if (auto ve = e.isVarExp())
        if (ve.var.isFuncDeclaration())
        {
            return e;
        }

    auto tup = e.isTupleExp();
    if (!tup)
        return e.ctfeInterpret();

    // Tuples need to be treated separately, since they are
    // allowed to contain a TypeExp in this case.

    Expressions* expsx = null;
    foreach (i, g; *tup.exps)
    {
        auto h = ctfeInterpretForPragmaMsg(g);
        if (h != g)
        {
            if (!expsx)
            {
                expsx = tup.exps.copy();
            }
            (*expsx)[i] = h;
        }
    }
    if (expsx)
    {
        auto te = new TupleExp(e.loc, expsx);
        expandTuples(te.exps);
        te.type = new TypeTuple(te.exps);
        return te;
    }
    return e;
}
