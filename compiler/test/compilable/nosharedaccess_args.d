// REQUIRED_ARGS: -preview=nosharedaccess

// Passing shared data to a function is fine as long as it isn't read by value.
import core.atomic : atomicLoad;

void byVal(int);
void byShared(shared int);
void byRef(ref shared int);
void byOut(out shared int);
void byPtr(shared(int)*);
void bySlice(shared(int)[]);
void byLazy(lazy int);

struct Getter
{
    int value;
    int get() shared { return atomicLoad(value); }
    alias get this;
}

struct S
{
    int value;
    int[2] array;
    Getter getter;
    int method() shared { return 0; }

    void test() shared
    {
        byRef(value);
        byPtr(&value);
        byRef(array[0]);
        bySlice(array); // refers to the array, doesn't copy it
        byVal(atomicLoad(value));
        byLazy(atomicLoad(value));
        byVal(method());
        byVal(getter); // calls `get`
    }
}

struct Explicit
{
    shared int value;
    int unshared;

    void test()
    {
        byRef(value);
        byOut(value);
        byPtr(&value);
        byVal(unshared);
        byShared(unshared);
    }
}

void test(ref shared S s, shared(S)* p, int local)
{
    byRef(s.value);
    byPtr(&p.value);
    bySlice(s.array);
    byVal(s.method());
    byVal(s.getter);
    byShared(local);
    byVal(cast(int) s.value);
}
