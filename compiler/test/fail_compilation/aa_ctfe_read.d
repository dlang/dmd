/* TEST_OUTPUT:
---
fail_compilation/aa_ctfe_read.d(13): Error: key `k` not found in associative array `["a":1]`
fail_compilation/aa_ctfe_read.d(14):        called from here: `readMissing()`
fail_compilation/aa_ctfe_read.d(18): Error: `notCtfe` cannot be interpreted at compile time, because it has no available source code
fail_compilation/aa_ctfe_read.d(19):        called from here: `readOther()`
---
*/

// Reading an AA literal in CTFE reports the same errors as interpreting all of it

enum int[string] aa = ["a": 1];
int readMissing() { string k = "z"; return aa[k]; }
enum missing = readMissing();

// A value other than the one read still has to be interpreted
int notCtfe() pure nothrow @safe;
int readOther() { string k = "a"; return ["a": 1, "b": notCtfe()][k]; }
enum other = readOther();
