class K
{
    class B(alias a)
    {

    }

    class D(alias a) : B!a
    {

    }

    class E(alias a) : B!1
    {

    }
}

void main()
{
    int a;
    auto k = new K;
    auto d = k.new K.D!a;
    auto e = k.new K.E!a;
}

// https://github.com/dlang/dmd/issues/19128
void call19128(alias f)()
{
    void inner() { f(); }
}

/// `call19128!target` must pass the enclosing frame through `inner` so `target` can access `n`.
void test19128a()
{
    int n;
    void target()() { ++n; }
    call19128!target();
}

/// A nested function declared inside a `static if` still needs the enclosing frame to access `n`.
void test19128b()
{
    int n;
    template conditional(bool enabled = true)
    {
        static if (enabled)
            void conditional() { ++n; }
    }
    call19128!conditional();
}

/// A template mixin can introduce a function that captures `n`.
void test19128c()
{
    int n;
    mixin template Ops() { void run() { ++n; } }
    template Mixed() { mixin Ops!(); alias Mixed = run; }
    call19128!Mixed();
}

/// A string mixin can introduce a function that captures `n`.
void test19128d()
{
    int n;
    template Generated() { mixin("void Generated() { ++n; }"); }
    call19128!Generated();
}

/// A static function needs no enclosing frame, so `&call19128!independent` must be a function pointer.
void test19128e()
{
    template independent() { static: void independent() {} }
    void function() fp = &call19128!independent;
}

/// An `extern(C)` function takes no context, so `&call19128!cfunc` must be a function pointer.
void test19128f()
{
    extern(C) void cfunc()() {}
    void function() fp = &call19128!cfunc;
}
