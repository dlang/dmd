/*
EXTRA_FILES: imports/fail1900a.d imports/fail1900b.d
TEST_OUTPUT:
---
fail_compilation/fail1900.d(27): Error: template `fail1900.Mix1a!().Foo` matches more than one template declaration:
fail_compilation/fail1900.d(14):        `Foo(ubyte x)`
and:
fail_compilation/fail1900.d(15):        `Foo(byte x)`
---
*/

template Mix1a()
{
    template Foo(ubyte x) {}
    template Foo(byte x) {}
}
template Mix1b()
{
    template Foo(int x) {}
}

mixin Mix1a;
mixin Mix1b;

void test1900a()
{
    alias x = Foo!1;
}

/*
TEST_OUTPUT:
---
fail_compilation/fail1900.d(44): Error: `Bar` matches conflicting symbols:
fail_compilation/imports/fail1900b.d(2):        template `imports.fail1900b.Bar(short n)`
fail_compilation/imports/fail1900a.d(2):        template `imports.fail1900a.Bar(int n)`
---
*/

import imports.fail1900a;
import imports.fail1900b;

void test1900b()
{
    enum x = Bar!1;
}

/*
TEST_OUTPUT:
---
fail_compilation/fail1900.d(70): Error: `Baz` matches conflicting symbols:
fail_compilation/fail1900.d(62):        template `fail1900.Mix2b!().Baz(int x)`
fail_compilation/fail1900.d(58):        template `fail1900.Mix2a!().Baz(byte x)`
---
*/

template Mix2a()
{
    template Baz(byte x) {}
}
template Mix2b()
{
    template Baz(int x) {}
}

mixin Mix2a;
mixin Mix2b;

void test1900c()
{
    alias x = Baz!1;
}

/*
TEST_OUTPUT:
---
fail_compilation/fail1900.d(98): Error: template `fail1900.T24525` matches more than one template declaration:
fail_compilation/fail1900.d(88):        `T24525(int x)`
and:
fail_compilation/fail1900.d(89):        `T24525(int x)`
fail_compilation/fail1900.d(99): Error: template `fail1900.U24525` matches more than one template declaration:
fail_compilation/fail1900.d(92):        `U24525(int x)`
and:
fail_compilation/fail1900.d(93):        `U24525(int x)`
---
*/

// https://github.com/dlang/dmd/issues/24525
template T24525(int x) {}
template T24525(int x) {}
template T24525(long x) {}

template U24525(int x) {}
template U24525(int x) {}
template U24525(alias x) {}

void test24525()
{
    alias x = T24525!1;
    alias y = U24525!1;
}
