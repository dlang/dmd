/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24498.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24498.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24498.di
// D import file generated from 'compilable/header24498.d'
alias string = int;
size_t slen(immutable(char)[] s, immutable(wchar)[] w, immutable(dchar)[] d);
---
*/

// https://github.com/dlang/dmd/issues/24498
alias string = int;
size_t slen(immutable(char)[] s, immutable(wchar)[] w, immutable(dchar)[] d) { return s.length; }
