/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24492.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24492.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24492.di
// D import file generated from 'compilable/header24492.d'
struct S
{
	ubyte tag = 1;
	align (1) {}
	int* ptr;
}
class C
{
	private {}
	int get();
}
---
*/

// https://github.com/dlang/dmd/issues/24492
struct S
{
    ubyte tag = 1;
    align(1) invariant { assert(tag == 1); }
    int* ptr;
}

class C
{
    private invariant { }
    int get() { return 7; }
}
