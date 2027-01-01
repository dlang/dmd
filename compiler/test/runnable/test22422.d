// https://github.com/dlang/dmd/issues/22422

class C {}
class D {}

struct S {
    ~this() {}
    D opIndex(size_t) { return new D; }
}

S makeS() {
    return S();
}

C foo() {
    return cast(C) makeS()[0];
}

// https://github.com/dlang/dmd/issues/22681
C viaCond(Object o, bool c) { return cast(C) (c ? o : null); }
C[] viaArray(Object o) { return cast(C[]) [o]; }
C[1] viaStaticArray(Object o) { return cast(C[1]) [o]; }
C[int] viaAssocArray(Object o) { return cast(C[int]) [0: o]; }

void main() {
    assert(foo() is null);

    Object o = new Object;
    C c = new C;

    assert(viaCond(o, true) is null);
    assert(viaCond(c, true) is c);
    assert(viaCond(o, false) is null);

    assert(viaArray(o)[0] is null);
    assert(viaStaticArray(o)[0] is null);
    assert(viaAssocArray(o)[0] is null);
}
