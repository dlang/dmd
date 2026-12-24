/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24784.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24784.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24784.di
// D import file generated from 'compilable/header24784.d'
extern (C++)
{
	extern (C) void cFn();
}
extern (C++, "ns")
{
	extern (C) void nsFn();
}
align (4)
{
	align (1) struct S
	{
		int x;
	}
}
---
*/

// https://github.com/dlang/dmd/issues/24784
extern (C++)
{
    extern (C) void cFn();
}

extern (C++, "ns")
{
    extern (C) void nsFn();
}

align (4)
{
    align (1) struct S
    {
        int x;
    }
}
