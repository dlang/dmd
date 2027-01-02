// https://github.com/dlang/dmd/issues/24860

interface A {}
final class B : A {}
final class C : A {}

void main()
{
    A[char] m = ['a': new B, 'b': new C];
    const(A)[string] n = ["b": new B, "c": new C];
}
