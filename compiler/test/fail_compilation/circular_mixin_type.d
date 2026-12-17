// https://github.com/dlang/dmd/issues/23992
/*
TEST_OUTPUT:
---
fail_compilation/circular_mixin_type.d(24): Error: circular `mixin` type definition
fail_compilation/circular_mixin_type.d(24): Error: `mixin(mixin(__traits(classInstanceSize, C1) ? "Object" : ""))` does not give a valid type
fail_compilation/circular_mixin_type.d(26): Error: circular `mixin` type definition
fail_compilation/circular_mixin_type.d(26): Error: `mixin(mixin(__traits(allMembers, C2).length ? "Object" : "Object"))` does not give a valid type
fail_compilation/circular_mixin_type.d(29): Error: circular `mixin` type definition
fail_compilation/circular_mixin_type.d(29): Error: `mixin(mixin(is(I : J) ? "J" : "J"))` does not give a valid type
fail_compilation/circular_mixin_type.d(31): Error: circular `mixin` type definition
fail_compilation/circular_mixin_type.d(31): Error: `mixin(mixin(__traits(allMembers, B).length ? "Object" : "Object"))` does not give a valid type
fail_compilation/circular_mixin_type.d(34): Error: circular `mixin` type definition
fail_compilation/circular_mixin_type.d(34): Error: `mixin(_error_)` does not give a valid type
fail_compilation/circular_mixin_type.d(35): Error: circular `mixin` type definition
fail_compilation/circular_mixin_type.d(35): Error: `mixin(_error_)` does not give a valid type
fail_compilation/circular_mixin_type.d(36): Error: circular `typeof` definition
fail_compilation/circular_mixin_type.d(36): Error: `mixin(_error_)` does not give a valid type
fail_compilation/circular_mixin_type.d(37): Error: circular `mixin` type definition
fail_compilation/circular_mixin_type.d(37): Error: `mixin(mixin("[__traits(allMembers, N4).length]"))` does not give a valid type
fail_compilation/circular_mixin_type.d(37): Error: `mixin([6LU])` does not give a valid type
---
*/
class C1 : mixin(__traits(classInstanceSize, C1) ? "Object" : "") {}

class C2 : mixin(__traits(allMembers, C2).length ? "Object" : "Object") {}

interface J {}
interface I : mixin(is(I : J) ? "J" : "J") {}

class A : mixin(__traits(allMembers, B).length ? "Object" : "Object") {}
class B : A {}

class N1 : mixin("mixin(__traits(allMembers, N1).length ? `Object` : `Object`)") {}
class N2 : mixin("mixin(q{mixin(__traits(allMembers, N2).length ? `Object` : `Object`)})") {}
class N3 : mixin("typeof(__traits(allMembers, N3).length ? Object.init : Object.init)") {}
class N4 : mixin("[__traits(allMembers, N4).length]") {}

// evaluating the base class may look at the derived class
class Base(T)
{
    static assert(__traits(hasMember, T, "x"));
}
class Derived : mixin("Base!Derived") { int x; }
class Derived2 : mixin("mixin(`Base!Derived2`)") { int x; }
