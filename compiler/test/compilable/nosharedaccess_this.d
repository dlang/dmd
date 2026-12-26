// REQUIRED_ARGS: -preview=nosharedaccess

// With -preview=nosharedaccess, shared fields may be initialized or
// referred to without reading their values. Cover both struct and class `this`.
import core.atomic : cas;

void byRef(ref shared int);
void byVal(int);

struct Nested
{
    int value;
}

struct SharedStruct
{
    int value;
    shared int explicitlyShared;
    Nested nested;
    Nested* indirect;

    // Construction may initialize fields before the shared instance is published.
    // Re-assigning and reading fields in the constructor is also fine.
    this(int initial) shared { value = initial; value = 2; int x = value; while (value < 10) value = value + 1; }
    // Returning an address or reference does not read the shared field value.
    shared(int)* address() return shared { return &value; }
    ref shared(int) reference() return shared { return value; }
    void useRef() shared
    {
        // Ref aliases and arguments refer to storage, including nested value fields.
        ref shared(int) aliasValue = value;
        byRef(aliasValue);
        byRef(value);
        byRef(nested.value);
        // Reaching a pointee field requires reading the shared pointer first.
        static assert(!__traits(compiles, () { auto p = &indirect.value; }));
        // CAS performs the value access atomically after taking the field address.
        cas(&value, 0, 1);
        address();
        reference();
    }
    // Explicitly shared fields also permit ref arguments and atomic access.
    void useExplicit()
    {
        byRef(explicitlyShared);
        cas(&explicitlyShared, 0, 1);
    }
}

class SharedClass
{
    int value;
    shared int explicitlyShared;
    Nested nested;
    Nested* indirect;

    // Construction may initialize fields before the shared instance is published.
    // Re-assigning and reading fields in the constructor is also fine.
    this(int initial) shared { value = initial; value = 2; int x = value; while (value < 10) value = value + 1; }
    // Returning an address or reference does not read the shared field value.
    shared(int)* address() shared { return &value; }
    ref shared(int) reference() shared { return value; }
    void useRef() shared
    {
        // Ref aliases and arguments refer to storage, including nested value fields.
        ref shared(int) aliasValue = value;
        byRef(aliasValue);
        byRef(value);
        byRef(nested.value);
        // Reaching a pointee field requires reading the shared pointer first.
        static assert(!__traits(compiles, () { auto p = &indirect.value; }));
        // CAS performs the value access atomically after taking the field address.
        cas(&value, 0, 1);
        address();
        reference();
    }
    // Explicitly shared fields also permit ref arguments and atomic access.
    void useExplicit()
    {
        byRef(explicitlyShared);
        cas(&explicitlyShared, 0, 1);
    }
    // Synchronized methods permit ordinary field reads and writes under the monitor.
    synchronized int read() { return value; }
    synchronized void write() { value = 1; }
}

struct Range
{
    int opApply(scope int delegate(int) dg) { return dg(1); }
}

// An unshared constructor hasn't published the object either
struct UnsharedConstructor
{
    shared int explicitlyShared;
    this(int initial)
    {
        explicitlyShared = initial;
        explicitlyShared = 2;
        int x = explicitlyShared;
        byVal(explicitlyShared);
    }
}

// Destructors and postblits own the object like constructors do
struct Lifetime
{
    int value;
    ~this() shared { value = 1; int x = value; }
}

struct LifetimeExplicit
{
    shared int value;
    this(this) { value = 1; int x = value; }
    ~this() { value = 1; int x = value; }
}

class LifetimeClass
{
    int value;
    ~this() shared { value = 1; int x = value; }
}

struct Templated
{
    int value;
    shared(int)* address()() shared return { return &value; }
    void useRef(T)() shared { byRef(value); cas(&value, T(0), T(1)); }
}

void instantiate(ref shared Templated t)
{
    t.address();
    t.useRef!int();
}

// Fields of nested value types, and inherited fields, are part of the object
struct Inner
{
    int value;
    int[2][2] matrix;
}

class Base
{
    int inherited;
    shared int inheritedExplicit;
    Inner[2] inners;
}

class Derived : Base
{
    Inner inner;

    this() shared
    {
        inherited = 1; inherited = 2;
        super.inherited = 3;
        int x = super.inherited;
        inner.value = 1; inner.value = 2;
        inner.matrix[1][0] = 1;
        x = inners[1].matrix[0][1];
        byVal(inner.value);
    }

    this(int)
    {
        inheritedExplicit = 1;
        int x = super.inheritedExplicit;
    }

    ~this() shared { inner.matrix[0][0] = inherited; }

    synchronized void locked()
    {
        inherited = 1;
        super.inherited = 2;
        inner.value = 3;
        inner.matrix[1][0] = super.inners[0].value;
        byVal(inner.value);
    }

    void refs() shared
    {
        auto p1 = &inherited;
        auto p2 = &super.inheritedExplicit;
        auto p3 = &inner.matrix[1][0];
        auto p4 = &super.inners[1].value;
        ref shared(int) r = inners[0].value;
    }

    // The body of a `foreach` over `opApply` is part of the enclosing function
    this(Range range) shared
    {
        foreach (i; range)
        {
            inherited = i;
            foreach (j; range)
                inner.value = inherited;
        }
    }

    synchronized void lockedForeach(Range range)
    {
        foreach (i; range)
        {
            inherited = i;
            foreach (j; range)
                inner.value = inherited;
        }
    }
}

class Outer
{
    class Nested {}
    this(Range range) shared
    {
        foreach (i; range)
            auto n = new shared Nested;
    }
}
