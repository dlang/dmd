// https://github.com/dlang/dmd/issues/20289

struct SumType()
{
    ArrayValue value;

    this(ArrayValue value)
    {
        this.value = value;
    }

    static if (__traits(compiles, hashOf(ElementValuePair.init)))
    {
        size_t toHash()
        {
            return 0;
        }
    }
}

struct ArrayValue
{
    ElementValue[] values;
}

struct ElementValuePair
{
    ElementValue elementValue;
}

alias ElementValue = SumType!();
