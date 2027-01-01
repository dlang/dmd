/**
 * Block initialization and assignment of plain data.
 *
 * License: $(HTTP www.boost.org/LICENSE_1_0.txt, Boost License 1.0)
 * Source: $(DRUNTIMESRC core/internal/array/_filling.d)
 */
module core.internal.array.filling;

// Slice and packed field destinations need not have word alignment.
private align(1) struct Packed(U)
{
    align(1) U bits;
}

// A zero fill needs no value argument, even for an aggregate destination.
private template Pattern(Dst, bool isZero)
{
    static if (isZero)
    {
        import core.internal.traits : AliasSeq;
        alias Pattern = AliasSeq!();
    }
    else
        alias Pattern = typeof(Dst.init[0]);
}

/**
 * When the length is known the compiler passes a pointer and supplies N.
 * Otherwise it passes a slice, whose length can become constant after inlining.
 * isZero refers to the representation, so e.g. -0.0 does not qualify.
 * The compiler evaluates the pattern into independent storage before the call.
 */
void _d_arrayfill(Dst, bool isZero, N...)(scope Dst dst, auto ref Pattern!(Dst, isZero) value)
    pure nothrow @nogc
{
    alias T = typeof(dst[0]);
    // Rebuilding T* or T[] after attribute inference can change its mangling.
    static assert(N.length ? is(Dst == E*, E) : is(Dst == E[], E));
    static if (N.length)
        enum count = N[0];
    else
        const count = dst.length;

    import core.internal.traits : Unqual;

    enum width = isZero ? 1 : T.sizeof;
    enum word = size_t.sizeof;
    version (D_SIMD)
        enum simd = true;
    else
        enum simd = false;
    version (D_AVX2)
        enum vectorSize = 32;
    else
        enum vectorSize = 16;

    static if (simd && !isZero && is(Unqual!T == __vector) && (T.sizeof == 16 || T.sizeof == 32))
    {
        import core.simd : storeUnaligned;
        static if (N.length && count <= 8)
        {
            pragma(inline, true);
            static foreach (i; 0 .. count)
                storeUnaligned(cast(Unqual!T*) dst + i, value);
        }
        else
        {
            foreach (i; 0 .. count)
                storeUnaligned(cast(Unqual!T*) dst + i, value);
        }
    }
    else static if (width == 1 || width == 2 || width == 4 || width == 8)
    {
        enum floating = !isZero && (is(Unqual!T == float) || is(Unqual!T == double));
        static if (floating) alias U = Unqual!T;
        else static if (width == 1) alias U = ubyte;
        else static if (width == 2) alias U = ushort;
        else static if (width == 4) alias U = uint;
        else alias U = ulong;

        static if (isZero)
            enum U pattern = 0;
        else static if (floating || __traits(isIntegral, T) && !is(T == __vector))
            const pattern = cast(U) value;
        else
            const pattern = (cast(const Packed!U*) &value).bits;

        // Larger unrolled bodies can exceed the inliner's cost limit.
        static if (simd && N.length && count * T.sizeof >= 16 && count * T.sizeof <= 10 * vectorSize)
        {
            pragma(inline, true);
            import core.simd : storeUnaligned;
            enum bytes = count * T.sizeof;
            enum size = bytes >= vectorSize ? vectorSize : 16;
            alias V = __vector(void[size]);
            const block = cast(V) cast(__vector(U[size / width])) pattern;
            static foreach (i; 0 .. (bytes - 1) / size)
                storeUnaligned(cast(V*) dst + i, block);
            storeUnaligned(cast(V*) (cast(ubyte*) dst + (bytes - size)), block);
        }
        else static if (N.length && !isZero && count <= 4)
        {
            pragma(inline, true);
            static foreach (i; 0 .. count)
                (cast(Packed!U*) dst)[i].bits = pattern;
        }
        else static if (N.length && !floating && width <= word && count * T.sizeof <= 4 * word)
        {
            pragma(inline, true);
            import core.internal.traits : AliasSeq;
            enum bytes = count * T.sizeof;
            static if (isZero)
                enum size_t bits = 0;
            else static if (word == 8 && width < word)
            {
                // A 32-bit multiply leaves the high product register free on x86-64.
                const half = cast(uint) pattern * (uint.max / U.max);
                const bits = (cast(ulong) half << 32) | half;
            }
            else
                const bits = pattern * (size_t.max / U.max);
            static foreach (i; 0 .. bytes / word)
                (cast(Packed!size_t*) dst)[i].bits = bits;
            static foreach (V; AliasSeq!(uint, ushort, ubyte))
                static if (V.sizeof < word && V.sizeof >= width && (bytes & V.sizeof))
                    (cast(Packed!V*) dst)[bytes / V.sizeof - 1].bits = cast(V) bits;
        }
        else static if (width == 1)
        {
            pragma(inline, true);
            import core.stdc.string : memset;
            static if (N.length)
                memset(cast(void*) dst, pattern, count * T.sizeof);
            else static if (!isZero)
            {
                auto p = cast(ubyte*) dst.ptr;
                if (count > 8)
                    memset(p, pattern, count);
                else if (count >= 4)
                {
                    const bits = pattern * 0x01010101u;
                    (cast(Packed!uint*) p).bits = bits;
                    (cast(Packed!uint*) (p + (count - 4))).bits = bits;
                }
                else if (count)
                {
                    p[0] = pattern;
                    p[count / 2] = pattern;
                    p[count - 1] = pattern;
                }
            }
            else
            {
                // Keep short clears as stores when inlining exposes the length.
                const bytes = count * T.sizeof;
                if (!(bytes % word) && bytes <= 4 * word)
                {
                    static foreach (i; 0 .. 4)
                        if (bytes >= (i + 1) * word)
                            (cast(Packed!size_t*) dst)[i].bits = 0;
                }
                else
                    memset(cast(void*) dst.ptr, 0, bytes);
            }
        }
        else
        {
            auto p = cast(Packed!U*) dst;
            enum lanes = 16 / width;
            static if (!simd)
            {
                foreach (i; 0 .. count)
                    p[i].bits = pattern;
            }
            else if (count < lanes)
            {
                if (count)
                {
                    // First, middle and last cover up to three elements.
                    p[0].bits = pattern;
                    static if (lanes >= 4)
                    {
                        p[count / 2].bits = pattern;
                        p[count - 1].bits = pattern;
                    }
                    if (lanes == 8 && count >= 4)
                    {
                        p[1].bits = pattern;
                        p[2].bits = pattern;
                        p[count - 2].bits = pattern;
                        p[count - 3].bits = pattern;
                    }
                }
            }
            else if (vectorSize == 32 && count < 2 * lanes)
            {
                import core.simd : storeUnaligned, void16;
                const block = cast(void16) cast(__vector(U[lanes])) pattern;
                storeUnaligned(cast(void16*) p, block);
                storeUnaligned(cast(void16*) (p + (count - lanes)), block);
            }
            else
            {
                import core.simd : storeUnaligned;
                alias V = __vector(void[vectorSize]);
                enum step = vectorSize / width;
                // Match the intrinsic operand type to keep the broadcast in a register.
                const block = cast(V) cast(__vector(U[step])) pattern;
                // End exactly at the upper bound, overlapping the preceding store if needed.
                auto end = cast(V*) (p + (count - step));
                for (auto v = cast(V*) p; v < end; ++v)
                    storeUnaligned(v, block);
                storeUnaligned(end, block);
            }
        }
    }
    else static if (simd && T.sizeof == 16)
    {
        // A 16-byte aggregate may arrive in two independent registers.
        auto p = cast(Packed!ulong*) dst;
        const data = cast(const Packed!ulong*) &value;
        const lo = data[0].bits;
        const hi = data[1].bits;
        static if (!N.length && word == 8)
        {
            import core.simd : __simd, XMM, storeUnaligned, void16, ulong2;
            const block = __simd(XMM.PUNPCKLQDQ,
                cast(void16) cast(ulong2) lo, cast(void16) cast(ulong2) hi);
            foreach (i; 0 .. count)
                storeUnaligned(cast(void16*) p + i, block);
        }
        else
        {
            foreach (i; 0 .. count)
            {
                p[2 * i].bits = lo;
                p[2 * i + 1].bits = hi;
            }
        }
    }
    else static if (simd && T.sizeof > 16 && T.sizeof <= 128)
    {
        import core.simd : loadUnaligned, storeUnaligned, void16;
        const src = cast(const ubyte*) &value;
        foreach (i; 0 .. count)
        {
            auto p = cast(ubyte*) dst + i * T.sizeof;
            static foreach (j; 0 .. (T.sizeof + 15) / 16)
            {{
                enum offset = (j + 1) * 16 > T.sizeof ? T.sizeof - 16 : j * 16;
                storeUnaligned(cast(void16*) (p + offset), loadUnaligned(cast(const void16*) (src + offset)));
            }}
        }
    }
    else static if (T.sizeof > 24)
    {
        import core.stdc.string : memcpy;
        foreach (i; 0 .. count)
            memcpy(cast(ubyte*) dst + i * T.sizeof, cast(const void*) &value, T.sizeof);
    }
    else static if (T.sizeof)
    {
        alias Bytes = ubyte[T.sizeof];
        foreach (i; 0 .. count)
            (cast(Bytes*) dst)[i] = *cast(const(Bytes)*) &value;
    }
}

// The compatibility entry point _memsetn receives the width at run time.
void _d_arrayfill()(scope void* dst, scope const void* value, size_t count, size_t width)
    pure nothrow @nogc
{
    import core.stdc.string : memcpy;
    foreach (i; 0 .. count)
        memcpy(cast(ubyte*) dst + i * width, value, width);
}
