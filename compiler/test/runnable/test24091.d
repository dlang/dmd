/*
The object file writers don't support section alignments above 16 for COFF, and above 8 for TLS on macOS.
DISABLED: win osx
*/
// https://github.com/dlang/dmd/issues/24091
// Other globals must not have a larger declared alignment, that would hide the bug.
struct S
{
    align(64) int field;
}

S tls;
S tlsInit = S(1);
__gshared S shared_;
__gshared S sharedInit = S(1);
__gshared S[2] array;

void main()
{
    static bool aligned(void* p) { return (cast(size_t) p) % 64 == 0; }

    assert(aligned(&tls));
    assert(aligned(&tlsInit));
    assert(aligned(&shared_));
    assert(aligned(&sharedInit));
    assert(aligned(&array));
}
