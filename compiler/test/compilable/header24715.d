/*
REQUIRED_ARGS: -o- -Hf${RESULTS_DIR}/compilable/header24715.di
OUTPUT_FILES: ${RESULTS_DIR}/compilable/header24715.di

TEST_OUTPUT:
---
=== ${RESULTS_DIR}/compilable/header24715.di
// D import file generated from 'compilable/header24715.d'
extern (C++, "ns1") extern (C++, "ns2") void cppFn(int x);
extern (C++, "ns1") extern (C++, "ns2") {}
extern (C++, "ns1") extern (C++, "ns2")
{
	void c1(int x);
	struct S
	{
		void m();
	}
	class C
	{
		void m();
	}
}
---
*/

// https://github.com/dlang/dmd/issues/24715
extern(C++, "ns1", "ns2")
void cppFn(int x);

extern(C++, "ns1", "ns2") {}

extern(C++, "ns1", "ns2") :
void c1(int x);
struct S { void m(); }
class C { void m(); }
