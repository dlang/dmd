/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24496.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24496.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24496.di
// D import file generated from 'compilable/header24496.d'
struct Tag
{
	int v;
}
enum Flag;
void fn(@(Tag(12), (Flag)) int x, @Tag(1) int y);
---
*/

// https://github.com/dlang/dmd/issues/24496
struct Tag { int v; }
enum Flag;

void fn(@(Tag(12), Flag) int x, @Tag(1) int y) {}
