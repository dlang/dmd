// Tests for the CTFE engine hook

module semantic.ctfe_engine;

import dmd.arraytypes : Expressions;
import dmd.dinterpret : ctfeEngine;
import dmd.expression : Expression, IntegerExp;
import dmd.expressionsem : toInteger;
import dmd.frontend : deinitializeDMD, initDMD;
import dmd.func : FuncDeclaration;
import dmd.typesem : nextOf;

import support : afterEach, beforeEach, compiles;

@beforeEach void initializeFrontend()
{
    initDMD();
}

@afterEach void deinitializeFrontend()
{
    ctfeEngine = null;
    deinitializeDMD();
}

@("ctfe engine - top-level calls go to the engine")
unittest
{
    // Runs `tenTimes` itself and leaves every other call to the interpreter
    Expression testEngine(FuncDeclaration fd, Expressions* arguments)
    {
        if (fd.ident.toString() != "tenTimes")
            return null;

        return new IntegerExp(fd.loc, (*arguments)[0].toInteger() * 10, fd.type.nextOf());
    }

    ctfeEngine = &testEngine;

    auto result = compiles(q{
        int tenTimes(int x) { return 0; }
        int one() { return 1; }
        int nested(int x) { return tenTimes(x); }

        static assert(tenTimes(one() + 1) == 20);
        static assert(one() == 1);
        static assert(nested(3) == 0); // the inner call is not top-level
    });
    assert(result, result.toString());
}
