/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24491.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24491.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24491.di
// D import file generated from 'compilable/header24491.d'
class C
{
	public int first();
	private int second();
	public int third();
}
---
*/

// https://github.com/dlang/dmd/issues/24491
class C
{
    private { public int first() { return 1; } }
    public { private int second() { return 2; } }
    private { protected { public int third() { return 3; } } }
}
