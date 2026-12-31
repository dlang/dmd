/*
TEST_OUTPUT:
---
fail_compilation/deprecated_override_marked.d(19): Error: `deprecated_override_marked.OverrideChild.foo` cannot be marked as `deprecated` because it is overriding a function in the base class
fail_compilation/deprecated_override_marked.d(23): Error: `deprecated_override_marked.OverrideChild.bar` cannot be marked as `deprecated` because it is overriding a function in the base class
---
*/
class OverrideParent
{
    void foo() {}
    void foo(int) {}

    void bar(int) {}
    void bar() {}
}

class OverrideChild : OverrideParent
{
    deprecated override void foo() {}
    override void foo(int) {}

    override void bar(int) {}
    deprecated override void bar() {}
}

class OverrideGrandChild : OverrideChild
{
    deprecated override void foo() {}
    override void foo(int) {}

    override void bar(int) {}
    deprecated override void bar() {}
}
