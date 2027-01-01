// https://issues.dlang.org/show_bug.cgi?id=22668
// REQUIRED_ARGS: -verrors=simple
// Overrides with same deprecated'ness are allowed

class SameParent
{
    deprecated void foo() {}
    void foo(int) {}

    void bar(int) {}
    deprecated void bar() {}
}

class SameChild : SameParent
{
    deprecated override void foo() {}
    override void foo(int) {}

    override void bar(int) {}
    deprecated override void bar() {}
}

/**
Only the parent declaration is deprecated

TEST_OUTPUT:
----
compilable/deprecated_override.d(44): Deprecation: `deprecated_override.IntroducingChild.foo` is overriding the deprecated method `deprecated_override.IntroducingParent.foo`
compilable/deprecated_override.d(48): Deprecation: `deprecated_override.IntroducingChild.bar` is overriding the deprecated method `deprecated_override.IntroducingParent.bar`
----
**/

class IntroducingParent
{
    deprecated void foo() {}
    void foo(int) {}

    void bar(int) {}
    deprecated void bar() {}
}

class IntroducingChild : IntroducingParent
{
    override void foo() {}
    override void foo(int) {}

    override void bar(int) {}
    override void bar() {}
}

// Unrelated to this path but should this error as well?

class IntroducingGrandchild : IntroducingChild
{
    override void foo() {}
    override void foo(int) {}

    override void bar(int) {}
    override void bar() {}
}

// Marking an overriding declaration `deprecated` is an error, see
// fail_compilation/deprecated_override_marked.d
