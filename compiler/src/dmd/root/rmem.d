/**
 * Allocate memory using `malloc` or the GC depending on the configuration.
 *
 * Copyright: Copyright (C) 1999-2026 by The D Language Foundation, All Rights Reserved
 * Authors:   Walter Bright, https://www.digitalmars.com
 * License:   $(LINK2 https://www.boost.org/LICENSE_1_0.txt, Boost License 1.0)
 * Source:    $(LINK2 https://github.com/dlang/dmd/blob/master/compiler/src/dmd/root/rmem.d, root/_rmem.d)
 * Documentation:  https://dlang.org/phobos/dmd_root_rmem.html
 * Coverage:    https://codecov.io/gh/dlang/dmd/src/master/compiler/src/dmd/root/rmem.d
 */

module dmd.root.rmem;

import core.exception : onOutOfMemoryError;
import core.stdc.stdio;
import core.stdc.stdlib;
import core.stdc.string;

import core.memory : GC;

nothrow:

// dmd 2.097: CTFE cannot cast on function, GDC bootstrap fails
enum UseBumpMalloc = __VERSION__ > 2_097;

extern (C++) struct Mem
{
    static char* xstrdup(const(char)* s) nothrow
    {
        if (!s)
            return null;

        if (isGCEnabled)
            return s[0 .. strlen(s) + 1].dup.ptr;

        static if (UseBumpMalloc)
        {
            auto size = strlen(s) + 1;
            auto p = cast(char*)pureBumpMalloc(size);
            p[0 .. size] = s[0 .. size];
            return p;
        }
        else
            return cast(char*)check(.strdup(s));
    }

    static void xfree(void* p) pure nothrow
    {
        if (isGCEnabled)
            return GC.free(p);

        static if (UseBumpMalloc)
            pureBumpFree(p);
        else
            pureFree(p);
    }

    static void* xmalloc(size_t size) pure nothrow
    {
        if (!size)
            return null;
        if (isGCEnabled)
            return GC.malloc(size);

        static if (UseBumpMalloc)
            return pureBumpMalloc(size);
        else
            return check(pureMalloc(size));
    }

    static void* xmalloc_noscan(size_t size) pure nothrow
    {
        if (!size)
            return null;
        if (isGCEnabled)
            return GC.malloc(size, GC.BlkAttr.NO_SCAN);

        static if (UseBumpMalloc)
            return pureBumpMalloc(size);
        else
            return check(pureMalloc(size));
    }

    static void* xcalloc(size_t size, size_t n) pure nothrow
    {
        if (!(size && n))
            return null;
        if (isGCEnabled)
            return GC.calloc(size * n);

        static if (UseBumpMalloc)
            return pureBumpCalloc(size, n);
        else
            return check(pureCalloc(size, n));
    }

    static void* xcalloc_noscan(size_t size, size_t n) pure nothrow
    {
        if (!(size && n))
            return null;
        if (isGCEnabled)
            return GC.calloc(size * n, GC.BlkAttr.NO_SCAN);

        static if (UseBumpMalloc)
            return pureBumpCalloc(size, n);
        else
            return check(pureCalloc(size, n));
    }

    static void* xrealloc(void* p, size_t size) pure nothrow
    {
        if (isGCEnabled)
            return GC.realloc(p, size);

        return xrealloc_nogc(p, size);
    }

    static void* xrealloc_noscan(void* p, size_t size) pure nothrow
    {
        if (isGCEnabled)
            return GC.realloc(p, size, GC.BlkAttr.NO_SCAN);

        return xrealloc_nogc(p, size);
    }

    static void* xrealloc_nogc(void* p, size_t size) pure nothrow
    {
        if (!size)
        {
            static if (UseBumpMalloc)
                pureBumpFree(p);
            else
                pureFree(p);
            return null;
        }
        static if (UseBumpMalloc)
            return pureBumpRealloc(p, size);
        else
            return check(pureRealloc(p, size));
    }

    static void* error() pure nothrow @nogc @safe
    {
        onOutOfMemoryError();
        assert(0);
    }

    /**
     * Check p for null. If it is, issue out of memory error
     * and exit program.
     * Params:
     *  p = pointer to check for null
     * Returns:
     *  p if not null
     */
    static void* check(void* p) pure nothrow @nogc @safe
    {
        return p ? p : error();
    }

    __gshared bool _isGCEnabled = true;

    // fake purity by making global variable immutable (_isGCEnabled only modified before startup)
    enum _pIsGCEnabled = cast(immutable bool*) &_isGCEnabled;

    static bool isGCEnabled() pure nothrow @nogc @safe
    {
        return *_pIsGCEnabled;
    }

    static void disableGC() nothrow @nogc
    {
        _isGCEnabled = false;
    }

    static void addRange(const(void)* p, size_t size) nothrow @nogc
    {
        if (isGCEnabled)
            GC.addRange(p, size);
    }

    static void removeRange(const(void)* p) nothrow @nogc
    {
        if (isGCEnabled)
            GC.removeRange(p);
    }
}

extern (C++) const __gshared Mem mem;

version (linux)
{
    // Chunks are aligned to the 2MB huge page size
    // Page faults make up huge chunk of compilation, this can speed up e.g. std.conv
    // unittest compilation from 1.3s to 1.0s, going from 200K to 30K page faults.
    enum CHUNK_SIZE = 16 * 1024 * 1024;
    private enum HUGE_PAGE_SIZE = 2 * 1024 * 1024;
}
else
    enum CHUNK_SIZE = 16 * 1024 * 1024 - 64; // leave room for malloc's header

enum DEFAULT_ALIGNMENT = 16;

__gshared size_t heappos = CHUNK_SIZE;
__gshared void* heapp;
__gshared size_t heapTotal = 0; // Total amount of memory allocated using malloc

private void* _allocmemoryNoFree(size_t m_size, size_t alignment, size_t prebytes = 0) nothrow @nogc
{
    size_t pos = (heappos + prebytes + alignment - 1) & -alignment;
    // The layout of the code is selected so the most common case is straight through
    // keep 2 bytes free, older host compilers can write past the end of an object (#22381)
    if (pos + m_size <= CHUNK_SIZE - 2)
    {
        heappos = pos + m_size;
        return heapp + pos;
    }

    prebytes = (prebytes + alignment - 1) & -alignment;
    m_size += prebytes;
    if (m_size >= CHUNK_SIZE)
    {
        heapTotal += m_size;
        return Mem.check(malloc(m_size)) + prebytes;
    }

    heapp = allocChunk();
    heapTotal += CHUNK_SIZE;
    heappos = m_size;
    return heapp + prebytes;
}

// druntime < 2.094 doesn't mark madvise nothrow @nogc
version (linux)
private extern (C) int madvise(void* addr, size_t length, int advice) nothrow @nogc;

/// Returns: a fresh chunk of `CHUNK_SIZE` bytes, on Linux backed by huge pages
package void* allocChunk() nothrow @nogc
{
    version (linux)
    {
        import core.sys.posix.sys.mman;
        import core.sys.linux.sys.mman : MADV_HUGEPAGE;

        enum prot = PROT_READ | PROT_WRITE;
        enum flags = MAP_PRIVATE | MAP_ANON;
        // usually aligned, since the kernel places it right below the previous chunk
        void* p = mmap(null, CHUNK_SIZE, prot, flags, -1, 0);
        if (p == MAP_FAILED)
            Mem.error();
        if (cast(size_t) p & (HUGE_PAGE_SIZE - 1))
        {
            // over-allocate so the chunk can be aligned to the huge page size, then trim
            munmap(p, CHUNK_SIZE);
            p = mmap(null, CHUNK_SIZE + HUGE_PAGE_SIZE, prot, flags, -1, 0);
            if (p == MAP_FAILED)
                Mem.error();
            const head = (-cast(size_t) p) & (HUGE_PAGE_SIZE - 1);
            if (head)
                munmap(p, head);
            munmap(p + head + CHUNK_SIZE, HUGE_PAGE_SIZE - head);
            p += head;
        }
        madvise(p, CHUNK_SIZE, MADV_HUGEPAGE);
        return p;
    }
    else
        return Mem.check(malloc(CHUNK_SIZE));
}

// Total amount of memory allocated using _d_allocmemory/allocmemoryNoFree
__gshared size_t allocatedNoFree = 0;

// callback for closures, or if the compiler does not yet use templated lowerings
extern (C) void* _d_allocmemory(size_t m_size) nothrow
{
    if (mem.isGCEnabled)
        return GC.malloc(m_size);

    allocatedNoFree += m_size;
    return _allocmemoryNoFree(m_size, DEFAULT_ALIGNMENT);
}

extern (D) void* allocmemoryNoFree(size_t m_size, size_t alignment) nothrow
{
    if (mem.isGCEnabled)
        return GC.malloc(m_size);

    allocatedNoFree += m_size;
    return _allocmemoryNoFree(m_size, alignment);
}

extern (C) pure @nogc nothrow
{
    /**
     * Pure variants of C's memory allocation functions `malloc`, `calloc`, and
     * `realloc` and deallocation function `free`.
     *
     * UNIX 98 requires that errno be set to ENOMEM upon failure.
     * https://linux.die.net/man/3/malloc
     * However, this is irrelevant for DMD's purposes, and best practice
     * protocol for using errno is to treat it as an `out` parameter, and not
     * something with state that can be relied on across function calls.
     * So, we'll ignore it.
     *
     * See_Also:
     *     $(LINK2 https://dlang.org/spec/function.html#pure-functions, D's rules for purity),
     *     which allow for memory allocation under specific circumstances.
     */
    pragma(mangle, "malloc") void* pureMalloc(size_t size) @trusted;

    /// ditto
    pragma(mangle, "calloc") void* pureCalloc(size_t nmemb, size_t size) @trusted;

    /// ditto
    pragma(mangle, "realloc") void* pureRealloc(void* ptr, size_t size) @system;

    /// ditto
    pragma(mangle, "free") void pureFree(void* ptr) @system;

}

static if (UseBumpMalloc)
{
    /////////////////////////////////////
    // replacement for C malloc/realloc/free using the bump-allocation
    // memory. It saves the size of the allocation before the returned
    // memory block.
    // It takes advantage of being single threaded, and allows releasing
    // all memory in one go with the bump allocator.

    enum smallAlignmentShift = 4;
    enum smallAlignment = 1 << smallAlignmentShift;
    enum maxSmallSize = 1024;
    __gshared void*[maxSmallSize >> smallAlignmentShift] firstSmallFree;

    enum largeAlignmentShift = 8;
    enum largeAlignment = 1 << largeAlignmentShift;
    enum maxLargeSize = 64 * 1024;
    __gshared void*[maxLargeSize >> largeAlignmentShift] firstLargeFree;

    enum hugeAlignment = 4096;
    __gshared void* firstHugeFree;

    version (BumpMallocStats)
    {
        __gshared ulong[maxSmallSize >> smallAlignmentShift] countSmallAlloc;
        __gshared ulong[maxSmallSize >> smallAlignmentShift] countSmallFree;
        __gshared ulong[maxLargeSize >> largeAlignmentShift] countLargeAlloc;
        __gshared ulong[maxLargeSize >> largeAlignmentShift] countLargeFree;
        __gshared ulong countHugeAlloc;
        __gshared ulong memHugeAlloc;
        __gshared ulong countHugeFree;
        __gshared ulong memHugeFree;
    }

    private void encodeSize(void* p, size_t size) pure nothrow
    {
        (cast(size_t*)p)[-1] = cast(size_t)size;
    }
    private size_t decodeSize(void* p) pure nothrow
    {
        return (cast(size_t*)p)[-1];
    }

    void* bumpMalloc(size_t size)
    {
        if (size <= maxSmallSize - smallAlignment)
        {
            size = (size + smallAlignment - 1) & ~(smallAlignment - 1);
            size_t bin = size >> smallAlignmentShift;
            version (BumpMallocStats) countSmallAlloc[bin]++;
            if (void* p = firstSmallFree[bin])
            {
                firstSmallFree[bin] = *cast(void**)p;
                return p;
            }
        }
        else if (size <= maxLargeSize - largeAlignment)
        {
            size = (size + largeAlignment - 1) & ~(largeAlignment - 1);
            size_t bin = size >> largeAlignmentShift;
            version (BumpMallocStats) countLargeAlloc[bin]++;
            if (void* p = firstLargeFree[bin])
            {
                firstLargeFree[bin] = *cast(void**)p;
                return p;
            }
        }
        else
        {
            size = (size + hugeAlignment - 1) & ~(hugeAlignment - 1);
            void** pfree = &firstHugeFree;
            version (BumpMallocStats) countHugeAlloc++;
            version (BumpMallocStats) memHugeAlloc += size;
            for (auto p = cast(void**)*pfree; p; p = cast(void**)*pfree)
            {
                if (decodeSize(p) == size)
                {
                    *pfree = *p;
                    return p;
                }
                pfree = p;
            }
        }
        enum alignment = real.alignof > double.alignof ? real.alignof : double.alignof;
        void* p = _allocmemoryNoFree(size, alignment, size_t.sizeof);
        encodeSize(p, size);
        return p;
    }

    void bumpFree(void* p)
    {
        if (!p)
            return;

        size_t size = decodeSize(p);
        if (size <= maxSmallSize - smallAlignment)
        {
            size_t bin = size >> smallAlignmentShift;

            *cast(void**)p = firstSmallFree[bin];
            firstSmallFree[bin] = p;
            version (BumpMallocStats) countSmallFree[bin]++;
        }
        else if (size <= maxLargeSize - largeAlignment)
        {
            size_t bin = size >> largeAlignmentShift;

            *cast(void**)p = firstLargeFree[bin];
            firstLargeFree[bin] = p;
            version (BumpMallocStats) countLargeFree[bin]++;
        }
        else
        {
            *cast(void**)p = firstHugeFree;
            firstHugeFree = p;
            version (BumpMallocStats) countHugeFree++;
            version (BumpMallocStats) memHugeFree += size;
        }
    }

    enum pureBumpMalloc = cast(void* function(size_t) pure nothrow)&bumpMalloc;
    enum pureBumpFree  = cast(void function(void*p) pure nothrow)&bumpFree;

    void* pureBumpCalloc(size_t size, size_t n) pure nothrow
    {
        size_t nsize = n * size;
        auto p = cast(ubyte*)pureBumpMalloc(nsize);
        p[0 .. nsize] = 0;
        return p;
    }

    void* pureBumpRealloc(void* p, size_t size) pure nothrow
    {
        if (!p)
            return pureBumpMalloc(size);

        size_t oldsize = decodeSize(p);
        size_t alignment =
            size <= maxSmallSize - smallAlignment ? smallAlignment :
            size <= maxLargeSize - largeAlignment ? largeAlignment : hugeAlignment;
        size_t oldalignment =
            oldsize <= maxSmallSize - smallAlignment ? smallAlignment :
            oldsize <= maxLargeSize - largeAlignment ? largeAlignment : hugeAlignment;

        if (alignment == oldalignment)
            if (((size + alignment - 1) & ~(alignment - 1)) == ((oldsize + alignment - 1) & ~(alignment - 1)))
                return p;

        void* np = pureBumpMalloc(size);
        const len = size < oldsize ? size : oldsize;
        np[0 .. len] = p[0 .. len];
        pureBumpFree(p);
        return np;
    }

    version (BumpMallocStats) shared static ~this()
    {
        for (size_t i = 1; i < firstSmallFree.length; i++)
        {
            size_t unused = 0;
            for (auto p = firstSmallFree[i]; p; p = *cast(void**)p)
                unused++;
            printf("%5zx-%5zx: %llu malloc, %llu free, %zu unused\n", i * smallAlignment - smallAlignment + 1, i * smallAlignment,
                   countSmallAlloc[i], countSmallFree[i], unused);
        }
        for (size_t i = 1; i < firstLargeFree.length; i++)
        {
            size_t unused = 0;
            for (auto p = firstLargeFree[i]; p; p = *cast(void**)p)
                unused++;
            printf("%5zx-%5zx: %llu malloc, %llu free, %zu unused\n", i * largeAlignment - largeAlignment + 1, i * largeAlignment,
                   countLargeAlloc[i], countLargeFree[i], unused);
        }
        size_t unused = 0;
        size_t unusedMem = 0;
        for (auto p = firstHugeFree; p; p = *cast(void**)p)
        {
            unused++;
            unusedMem += (cast(size_t*)p)[1];
        }
        printf(">=%9x: %llu malloc, %llu free, %zd MB - %zd MB, %zu unused (%zd MB)\n", maxLargeSize,
               countHugeAlloc, countHugeFree, memHugeAlloc >> 20, memHugeFree >> 20,
               unused, unusedMem);
    }
} // UseBumpMalloc

/**
Makes a shallow copy of a class instance in newly allocated storage.
The copy shares any objects referenced by the original.

Params:
    T = static class type of `src`
    src = non-null instance to copy
    size = instance size in bytes. Defaults to the size of an instance of `T`.
        Pass the full size of the derived class when copying through a base
        class reference.

Returns: A copy of `src` allocated with `mem.xmalloc`.
*/
package(dmd) T shallowCopy(T)(T src, size_t size = __traits(classInstanceSize, T))
if (is(T == class))
{
    auto dest = cast(T)mem.xmalloc(size);
    shallowCopy(dest, src, size);
    return dest;
}

/**
Copies a class instance into caller-provided storage without running a
constructor. The copy shares any objects referenced by the original.

Params:
    T = static class type of the source and destination
    dest = suitably aligned, writable storage of at least `size` bytes
        that does not overlap `src`
    src = non-null instance to copy
    size = full instance size in bytes, including any derived class fields
*/
package(dmd) void shallowCopy(T)(T dest, const T src, size_t size) @nogc pure
if (is(T == class))
{
    (cast(void*)dest)[0 .. size] = (cast(const(void)*)src)[0 .. size];
}

/**
Makes a null-terminated copy of the given string on newly allocated memory.
The null-terminator won't be part of the returned string slice. It will be
at position `n` where `n` is the length of the input string.

Params:
    s = string to copy

Returns: A null-terminated copy of the input array.
*/
extern (D) char[] xarraydup(scope const(char)[] s) pure nothrow
{
    if (!s)
        return null;

    auto p = cast(char*)mem.xmalloc_noscan(s.length + 1);
    char[] a = p[0 .. s.length];
    a[] = s[0 .. s.length];
    p[s.length] = 0;    // preserve 0 terminator semantics
    return a;
}

///
pure nothrow unittest
{
    auto s1 = "foo";
    auto s2 = s1.xarraydup;
    s2[0] = 'b';
    assert(s1 == "foo");
    assert(s2 == "boo");
    assert(*(s2.ptr + s2.length) == '\0');
    string sEmpty;
    assert(sEmpty.xarraydup is null);
}

/**
Makes a copy of the given array on newly allocated memory.

Params:
    s = array to copy

Returns: A copy of the input array.
*/
extern (D) T[] arraydup(T)(const scope T[] s) pure nothrow
{
    if (!s)
        return null;

    const dim = s.length;
    auto p = (cast(T*)mem.xmalloc_noscan(T.sizeof * dim))[0 .. dim];
    p[] = s;
    return p;
}

///
pure nothrow unittest
{
    auto s1 = [0, 1, 2];
    auto s2 = s1.arraydup;
    s2[0] = 4;
    assert(s1 == [0, 1, 2]);
    assert(s2 == [4, 1, 2]);
    string sEmpty;
    assert(sEmpty.arraydup is null);
}

static if(__VERSION__ >= 2_096):
// access to conservative GC not available before this version, so we cannot proxy it

/////////////////////////////////////
// BumpPointerGC is a GC that uses the bump-pointer for most allocations, i.e.
//  it never frees anything, but uses the conservative GC for arrays
//
// Retrictions:
//  realloc and extend don't work on memory allocated without BlkAttr.APPENDABLE
//
import core.gc.gcinterface : GCInterface = GC, Root, Range, RootIterator, RangeIterator;
import core.internal.gc.impl.conservative.gc;

private extern(C) pragma(crt_constructor) void register_bump_gc()
{
    import core.gc.registry;
    registerGCFactory("bump", &BumpPointerGC.initialize);
}

class BumpPointerGC : GCInterface
{
    GCInterface gc;
    ulong allocated;

    static GCInterface initialize()
    {
        import core.lifetime : emplace;

        align(DEFAULT_ALIGNMENT) __gshared ubyte[__traits(classInstanceSize, BumpPointerGC)] buf;
        assert(typeid(BumpPointerGC).initializer().length == buf.length);
        return emplace!BumpPointerGC(buf[]);
    }

    this()
    {
        import core.lifetime : emplace;

        // unfortunately, registry cannot be invoked twice, and
        // initialize for ConservativeGC is private
        align(DEFAULT_ALIGNMENT) __gshared ubyte[__traits(classInstanceSize, ConservativeGC)] buf;
        assert(typeid(ConservativeGC).initializer().length == buf.length);
        gc = emplace!ConservativeGC(buf[]);
        gc.disable();
    }

    ~this()
    {
        destroy(gc);

        import core.gc.config;
        if (config.profile)
            printf("\tAllocated by BumpGC:  %llu MB + %zd MB of %zd\n", allocated >> 20, allocatedNoFree >> 20, heapTotal >> 20);
    }

    void enable()
    {
        // never enable collection in the conservative GC, memory from the
        // bump-pointer-allocation is not scanned
    }
    void disable()
    {
        gc.disable();
    }

    void collect() nothrow
    {
        gc.collect();
    }

    static if(__VERSION__ < 2_109)
        void collectNoStack() nothrow
        {
            gc.collectNoStack();
        }

    void minimize() nothrow
    {
        gc.minimize();
    }
    uint getAttr(void* p) nothrow
    {
        return gc.getAttr(p);
    }
    uint setAttr(void* p, uint mask) nothrow
    {
        return gc.setAttr(p, mask);
    }
    uint clrAttr(void* p, uint mask) nothrow
    {
        return gc.clrAttr(p, mask);
    }

    static size_t determineAlignment(uint bits) nothrow
    {
        static if (is(typeof(GC.BlkAttr.ALIGNMENT_MASK)))
        {
            auto alignAttr = cast(GC.BlkAttr)(bits & GC.BlkAttr.ALIGNMENT_MASK);
            return alignAttr ? GC.convertBlkAttrToAlignment(alignAttr) : DEFAULT_ALIGNMENT;
        }
        else
            return DEFAULT_ALIGNMENT;
    }

    void* malloc(size_t size, uint bits, const TypeInfo ti) nothrow
    {
        if (bits & GC.BlkAttr.APPENDABLE)
            return gc.malloc(size, bits, ti);
        version (none)
            assert(ti, "unexpected malloc, this usually happens for closure allocations");
        allocated += size;
        return _allocmemoryNoFree(size, determineAlignment(bits));
    }

    GC.BlkInfo qalloc(size_t size, uint bits, scope const TypeInfo ti) nothrow
    {
        if (bits & GC.BlkAttr.APPENDABLE)
            return gc.qalloc(size, bits, ti);
        allocated += size;
        GC.BlkInfo bi;
        bi.base = _allocmemoryNoFree(size, determineAlignment(bits));
        bi.size = size;
        return bi;
    }

    void* calloc(size_t size, uint bits, const TypeInfo ti) nothrow
    {
        if (bits & GC.BlkAttr.APPENDABLE)
            return gc.calloc(size, bits, ti);
        allocated += size;
        auto p = cast(ubyte*)_allocmemoryNoFree(size, determineAlignment(bits));
        p[0 .. size] = 0;
        return p;
    }

    void* realloc(void* p, size_t size, uint bits, const TypeInfo ti) nothrow
    {
        if (!p || gc.query(p).base)
            return gc.realloc(p, size, bits, ti);
        assert(false, "GC.realloc must not be called on non-GC memory");
    }

    size_t extend(void* p, size_t minsize, size_t maxsize, const TypeInfo ti) nothrow
    {
        if (gc.query(p).base)
            return gc.extend(p, minsize, maxsize, ti);
        assert(false, "GC.extend must not be called on non-GC memory");
    }

    size_t reserve(size_t size) nothrow
    {
        return gc.reserve(size);
    }

    void free(void* p) nothrow
    {
        gc.free(p);
    }

    void* addrOf(void* p) nothrow
    {
        return gc.addrOf(p);
    }
    size_t sizeOf(void* p) nothrow
    {
        return gc.sizeOf(p);
    }

    GC.BlkInfo query(void* p) nothrow
    {
        return gc.query(p);
    }

    GC.Stats stats() nothrow
    {
        return gc.stats();
    }
    GC.ProfileStats profileStats() nothrow
    {
        return gc.profileStats();
    }

    void addRoot(void* p) nothrow @nogc
    {
        gc.addRoot(p);
    }
    void removeRoot(void* p) nothrow @nogc
    {
        gc.removeRoot(p);
    }
    @property RootIterator rootIter() @nogc
    {
        return gc.rootIter();
    }

    void addRange(void* p, size_t sz, const TypeInfo ti) nothrow @nogc
    {
        gc.addRange(p, sz, ti);
    }
    void removeRange(void* p) nothrow @nogc
    {
        gc.removeRange(p);
    }

    @property RangeIterator rangeIter() @nogc
    {
        return gc.rangeIter();
    }

    static if (__VERSION__ >= 2087)
        void runFinalizers(scope const void[] segment) nothrow
        {
            gc.runFinalizers(segment);
        }
    else
        void runFinalizers(in void[] segment) nothrow
        {
            gc.runFinalizers(segment);
        }

    bool inFinalizer() nothrow
    {
        return gc.inFinalizer();
    }
    ulong allocatedInCurrentThread() nothrow
    {
        return gc.allocatedInCurrentThread();
    }

    static if(__VERSION__ >= 2_111)
    {
        void[] getArrayUsed(void *ptr, bool atomic = false) nothrow
        {
            return gc.getArrayUsed(ptr, atomic);
        }
        bool expandArrayUsed(void[] slice, size_t newUsed, bool atomic = false) nothrow @safe
        {
            return gc.expandArrayUsed(slice, newUsed, atomic);
        }
        size_t reserveArrayCapacity(void[] slice, size_t request, bool atomic = false) nothrow @safe
        {
            return gc.reserveArrayCapacity(slice, request, atomic);
        }
        bool shrinkArrayUsed(void[] slice, size_t existingUsed, bool atomic = false) nothrow
        {
            return gc.shrinkArrayUsed(slice, existingUsed, atomic);
        }
    }
    static if(__VERSION__ >= 2_112)
    {
        import core.thread.threadbase : ThreadBase;
        void initThread(ThreadBase thread) nothrow @nogc
        {
            gc.initThread(thread);
        }
        void cleanupThread(ThreadBase thread) nothrow @nogc
        {
            gc.cleanupThread(thread);
        }
    }
}
