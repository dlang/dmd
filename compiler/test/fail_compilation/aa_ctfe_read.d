/* TEST_OUTPUT:
---
fail_compilation/aa_ctfe_read.d(15): Error: key `k` (value `"z"`) not found in associative array `["a":1]`
fail_compilation/aa_ctfe_read.d(16):        called from here: `readMissing()`
fail_compilation/aa_ctfe_read.d(20): Error: `notCtfe` cannot be interpreted at compile time, because it has no available source code
fail_compilation/aa_ctfe_read.d(21):        called from here: `readOther()`
fail_compilation/aa_ctfe_read.d(24): Error: key `keys[i++]` (value `"z"`) not found in associative array `["a":1]`
fail_compilation/aa_ctfe_read.d(25):        called from here: `readOnce()`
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

// The key must be evaluated only once
int readOnce() { string[] keys = ["z", "a"]; size_t i; return aa[keys[i++]]; }
enum once = readOnce();
