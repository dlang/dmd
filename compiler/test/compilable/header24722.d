/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24722.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24722.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24722.di
// D import file generated from 'compilable/header24722.d'
mixin template Foo()
{
	int x;
}
mixin template EponVar()
{
	int EponVar;
}
struct S
{
	mixin Foo!();
}
---
*/

// https://github.com/dlang/dmd/issues/24722
mixin template Foo()
{
    int x;
}

mixin template EponVar()
{
    int EponVar;
}

struct S
{
    mixin Foo!();
}
