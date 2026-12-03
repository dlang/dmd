/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24497.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24497.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24497.di
// D import file generated from 'compilable/header24497.d'
struct S
{
	int x;
	auto fn(T)(T k) scope
	{
		return x;
	}
	int* rs(T)(T k) scope return
	{
		return &x;
	}
}
---
*/

// https://github.com/dlang/dmd/issues/24497
struct S
{
    int x;
    scope auto fn(T)(T k) { return x; }
    scope int* rs(T)(T k) return { return &x; }
}
