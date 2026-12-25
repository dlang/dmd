/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24792.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24792.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24792.di
// D import file generated from 'compilable/header24792.d'
template V(T)
{
	T V;
}
---
*/

// https://github.com/dlang/dmd/issues/24792
template V(T)
{
    T V;
}
