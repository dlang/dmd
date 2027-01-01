/* REQUIRED_ARGS: -preview=nosharedaccess
TEST_OUTPUT:
---
fail_compilation/nosharedaccess_this.d(105): Error: direct access to shared `this.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(106): Error: direct access to shared `this.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(107): Error: direct access to shared `this.explicitlyShared` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(108): Error: direct access to shared `this.explicitlyShared` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(116): Error: direct access to shared `this.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(117): Error: direct access to shared `this.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(118): Error: direct access to shared `this.explicitlyShared` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(119): Error: direct access to shared `this.explicitlyShared` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(228): Error: direct access to shared `this.inherited` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(229): Error: direct access to shared `super.inherited` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(230): Error: direct access to shared `this.inner.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(231): Error: direct access to shared `this.array[0]` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(232): Error: direct access to shared `this.inherited` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(234): Error: direct access to shared `this.inherited` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(239): Error: direct access to shared `this.inheritedExplicit` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(240): Error: direct access to shared `this.inheritedExplicit` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(249): Error: direct access to shared `this.slice[0]` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(250): Error: direct access to shared `(*this.pointer).value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(251): Error: direct access to shared `this.object.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(256): Error: direct access to shared `this.slice[0]` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(257): Error: direct access to shared `(*this.pointer).value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(258): Error: direct access to shared `this.object.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(259): Error: direct access to shared `*this.pointer` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(265): Error: direct access to shared `this.inherited` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(266): Error: direct access to shared `this.inherited` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(268): Error: direct access to shared `this.inherited` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(273): Error: direct access to shared `this.inherited` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(274): Error: direct access to shared `this.inherited` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(278): Error: direct access to shared `this.inherited` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(284): Error: direct access to shared `this.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(292): Error: direct access to shared `rhs.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(303): Error: direct access to shared `this.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(309): Error: direct access to shared `this.this.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(310): Error: direct access to shared `this.this.value` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(243): Error: direct access to shared `this.inherited` is not allowed, see `core.atomic`
fail_compilation/nosharedaccess_this.d(244): Error: template instance `nosharedaccess_this.Derived.templated!()` error instantiating
---
*/

// With -preview=nosharedaccess, both reading and writing a shared field
// directly must fail. Repeat the cases for struct and class receivers:
// - read/write access value through an implicitly shared this in shared methods.
// - readExplicit/writeExplicit access an explicitly shared field in ordinary
//   methods, where this itself is not shared.
// Keep the diagnostic line numbers stable as these explanations change.
#line 100
struct SharedStruct
{
    int value;
    shared int explicitlyShared;
    // The shared receiver makes value shared for both the read and the write.
    int read() shared { return value; }
    void write() shared { value = 1; }
    int readExplicit() { return explicitlyShared; }
    void writeExplicit() { explicitlyShared = 1; }
}

class SharedClass
{
    int value;
    shared int explicitlyShared;
    // The shared receiver makes value shared for both the read and the write.
    int read() shared { return value; }
    void write() shared { value = 1; }
    int readExplicit() { return explicitlyShared; }
    void writeExplicit() { explicitlyShared = 1; }
}

#line 200
void byVal(int);

struct Range
{
    int opApply(scope int delegate(int) dg) { return dg(1); }
}

struct Inner
{
    int value;
}

class Base
{
    int inherited;
    shared int inheritedExplicit;
}

class Derived : Base
{
    Inner inner;
    int[2] array;
    int[] slice;
    Inner* pointer;
    SharedClass object;

    void sharedMethod(Range range) shared
    {
        inherited = 1;
        super.inherited = 1;
        inner.value = 1;
        array[0] = 1;
        byVal(inherited);
        foreach (i; range)
            inherited = i;
    }

    void unsharedMethod()
    {
        inheritedExplicit = 1;
        byVal(inheritedExplicit);
    }

    void templated()() shared { inherited = 1; }
    alias instance = templated!();

    // Neither the constructor nor the lock protects data behind an indirection
    this() shared
    {
        slice[0] = 1;
        pointer.value = 1;
        int x = object.value;
    }

    synchronized void lockedIndirection()
    {
        slice[0] = 1;
        pointer.value = 1;
        object.value = 1;
        auto p = &pointer.value;
    }

    // Nested functions and delegates can outlive the constructor and the lock
    this(Range range) shared
    {
        void nested() { inherited = 1; }
        auto dg = () { foreach (i; range) inherited = i; };
        foreach (i; range)
            auto lambda = () => inherited;
    }

    synchronized void lockedNested()
    {
        void nested() { inherited = 1; }
        auto dg = () { inherited = 1; };
    }

    // An overriding function may call the contract without holding the lock
    synchronized void lockedContract() in (inherited == 0) {}
}

struct Invariant
{
    shared int value;
    invariant { assert(value == 0); }
}

struct Copyable
{
    int value;

    // Only `this` is exclusively owned, not the source
    this(ref shared Copyable rhs) shared { value = rhs.value; }
}

class Outer
{
    int value;

    this() shared
    {
        class Local
        {
            this() shared { value = 1; }
        }
    }

    class Nested
    {
        this() shared { int x = value; }
        synchronized void locked() { value = 1; }
    }
}
