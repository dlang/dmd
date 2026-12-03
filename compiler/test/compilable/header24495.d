/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24495.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24495.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24495.di
// D import file generated from 'compilable/header24495.d'
int tf(T)(T x)
{
	struct Local
	{
		static int val = 1;
		static this()
		{
			val = 99;
		}
		shared static ~this()
		{
			val = 0;
		}
	}
	return Local.val;
}
static this();
---
*/

// https://github.com/dlang/dmd/issues/24495
int tf(T)(T x)
{
    struct Local
    {
        static int val = 1;
        static this() { val = 99; }
        shared static ~this() { val = 0; }
    }
    return Local.val;
}

static this() {}
