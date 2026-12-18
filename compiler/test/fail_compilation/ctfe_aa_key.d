/*
TEST_OUTPUT:
---
fail_compilation/ctfe_aa_key.d(13): Error: key `"z"` not found in associative array `["a":1]`
fail_compilation/ctfe_aa_key.d(11): Error: key `k` not found in associative array `["a":1]`
fail_compilation/ctfe_aa_key.d(14):        called from here: `get("z")`
---
*/

enum int[string] aa = ["a": 1];
int get(string k) { return aa[k]; }

enum x = aa["z"];
enum y = get("z");
