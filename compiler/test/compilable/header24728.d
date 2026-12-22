/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24728.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24728.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24728.di
// D import file generated from 'compilable/header24728.d'
struct S
{
	deprecated("use b2") int b;
}
deprecated("blk")
{
	extern int h;
	void k();
}
---
*/

// https://github.com/dlang/dmd/issues/24728
struct S
{
    deprecated("use b2") int b;
}

deprecated("blk")
{
    int h;
    void k() {}
}
