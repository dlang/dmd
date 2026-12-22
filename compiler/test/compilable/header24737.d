/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24737.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24737.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24737.di
// D import file generated from 'compilable/header24737.d'
enum E
{
	deprecated("use a") b,
	deprecated c,
	deprecated("use d") e = 4,
}
---
*/

// https://github.com/dlang/dmd/issues/24737
enum E
{
    deprecated("use a") b,
    deprecated c,
    deprecated("use d") e = 4,
}
