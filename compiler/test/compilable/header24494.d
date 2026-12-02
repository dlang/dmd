/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24494.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24494.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24494.di
// D import file generated from 'compilable/header24494.d'
struct Tag
{
	int v;
}
enum Flag;
enum E
{
	@(Tag(1), (Flag)) a = 10,
	@(Tag(2)) b,
	c,
}
---
*/

// https://github.com/dlang/dmd/issues/24494
struct Tag { int v; }
enum Flag;

enum E
{
    @(Tag(1), Flag) a = 10,
    @Tag(2) b,
    c,
}
