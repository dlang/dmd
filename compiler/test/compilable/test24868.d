/+
https://github.com/dlang/dmd/issues/24868
EXTRA_SOURCES: imports/use24868.d
COMPILED_IMPORTS: imports/late24868.d
LINK:
+/

struct S()
{
    void g()
    {
        import imports.late24868;
    }
}

alias A() = S!();
