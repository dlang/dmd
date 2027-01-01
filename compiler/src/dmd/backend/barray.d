/**
 * Generic resizeable array
 *
 * Compiler implementation of the
 * $(LINK2 https://www.dlang.org, D programming language).
 *
 * Copyright:   Copyright (C) 2018-2026 by The D Language Foundation, All Rights Reserved
 * Authors:     $(LINK2 https://www.digitalmars.com, Walter Bright)
 * License:     $(LINK2 https://www.boost.org/LICENSE_1_0.txt, Boost License 1.0)
 * Source:      $(LINK2 https://github.com/dlang/dmd/blob/master/compiler/src/dmd/backend/barray.d, backend/barray.d)
 * Documentation: https://dlang.org/phobos/dmd_backend_barray.html
 */

module dmd.backend.barray;

import core.stdc.stdio;
import core.stdc.stdlib;

nothrow:
@safe:


import dmd.backend.global : err_nomem;

/*************************************
 * A reusable array that ratchets up in capacity.
 */
struct Barray(T)
{
    /**********************
     * Set useable length of array.
     * Params:
     *  length = minimum number of elements in array
     */
    @trusted
    void setLength(size_t length)
    {
        static void enlarge(ref Barray barray, size_t length)
        {
            pragma(inline, false);
            assert(length < size_t.max / (2 * T.sizeof));       // conservative overflow check
            auto newcap = (barray.capacity == 0) ? length : length + (length >> 1);
            barray.capacity = (newcap + 15) & ~15;
            T* p = cast(T*)realloc(barray.array.ptr, barray.capacity * T.sizeof);
            if (length && !p)
            {
                version (unittest)
                    assert(0);
                else
                    err_nomem();
            }
            barray.array = p[0 .. length];
        }

        if (length <= capacity)
            array = array.ptr[0 .. length];     // the fast path
        else
            enlarge(this, length);              // the slow path
    }

    /**********************
     * Resets length of array to 0 without
     * free'ing the array memory. This
     * sets it up for re-using the memory.
     */
    void reset()
    {
        setLength(0);
    }

    /*******************
     * Append element t to array.
     * Params:
     *  t = element to append
     */
    void push(T t)
    {
        const i = array.length;
        setLength(i + 1);
        array[i] = t;
    }

    /*******************
     * Append a 0-initialized element of T to array
     * Returns:
     *  pointer to appended element
     */
    @trusted
    T* push()
    {
        const i = array.length;
        setLength(i + 1);
        auto p = &array[i];
        static if (__VERSION__ >= 2_083 && __traits(isZeroInit, T))
            *p = T.init;
        else
            (cast(ubyte*)p)[0 .. T.sizeof] = 0;
        return p;
    }

    /********************************
     * Insert element at index i, rippling every element
     * after it to the right.
     * Params:
     *  i = indext to insert element at
     *  e = element to insert
     */
    void insert(T e, size_t i)
    {
        setLength(array.length + 1);
        for (size_t j = array.length - 1; i < j; --j)
        {
            array[j] = array[j - 1];
        }
        array[i] = e;
    }

    /**********************
     * Move the last element from the array into [i].
     * Reduce the array length by one.
     * Params:
     *  i = index of element to remove
     */
    void remove(size_t i)
    {
        const len = array.length - 1;
        if (i != len)
        {
            array[i] = array[len];
        }
        setLength(len);
    }

    /**********************
     * Subtract element at index i from the array.
     * Ripple the elements after i to the left 1 place.
     * Reduce the array length by one.
     * Params:
     *  i = index of element to subtract
     */
    void subtracti(size_t i)
    {
        while (i + 1 < array.length)
        {
            array[i] = array[i + 1];
            ++i;
        }
        setLength(array.length - 1);
    }

    /**********************
     * Subtract element from the array.
     * Ripple the elements after it to the left 1 place.
     * Reduce the array length by one.
     * Params:
     *  t = element to subtract
     * Returns:
     *  true if element was found and subtracted
     */
    bool subtract(T t)
    {
        foreach (i, ref e; array)
        {
            if (t == e)
            {
                subtracti(i);
                return true; // t was found at index i
            }
        }
        return false; // t is not in array
    }

    /******************************
     * Reverse contents of array.
     */
    void reverse()
    {
        size_t i = 0;
        size_t j = array.length;
        if (j)
            while (i < --j)
            {
                auto t = array[i];
                array[i] = array[j];
                array[j] = t;
                ++i;
            }
    }

    /******************************
     * Returns: true if arrays have equal contents
     */
    bool equals(ref const Barray rhs)
    {
        if (array.length != rhs.length)
            return false;
        foreach (i, ref t; array)
        {
            if (t != rhs.array[i])
                return false;
        }
        return true;
    }

    /***********************
     * Move contents of `rhs` to `this`.
     */
    void move(ref Barray rhs)
    {
        dtor();
        array = rhs.array;
        capacity = rhs.capacity;

        rhs.array = null;
        rhs.capacity = 0;
    }

    /******************
     * Release all memory used.
     */
    @trusted
    void dtor()
    {
        free(array.ptr);
        array = null;
        capacity = 0;
    }

    alias array this;
    T[] array;

  private:
    size_t capacity;
}

unittest
{
    Barray!int a;
    a.setLength(10);
    assert(a.length == 10);
    a.setLength(4);
    assert(a.length == 4);
    foreach (i, ref v; a[])
        v = cast(int) i * 2;
    foreach (i, ref const v; a[])
        assert(v == i * 2);
    a.remove(3);
    assert(a.length == 3);
    a.push(50);
    a.remove(1);
    assert(a[1] == 50);
    a.subtracti(0);
    assert(a[0] == 50);
    a.dtor();
    assert(a.length == 0);

    a.reverse();
    a.push(1);
    a.push(2);
    a.reverse();
    assert(a[0] == 2);
    assert(a[1] == 1);
    a.push(3);
    a.reverse();
    assert(a[0] == 3);
    assert(a[1] == 1);
    assert(a[2] == 2);  // 3,1,2

    assert(a.equals(a));
    a.subtract(3);      // 1,2
    assert(a.length == 2);
    assert(a[0] == 1);
    assert(a[1] == 2);

    Barray!(int) b;
    b.move(a);
    assert(b.length == 2);
    assert(a.length == 0);
    assert(b[1] == 2);
    a.move(b);

    a[0] = 3;
    a[1] = 1;
    a.insert(5,0);   // 5,3,1
    a.insert(4,1);   // 5,4,3,1
    a.insert(6,4);   // 5,4,3,1,6
    assert(a.length == 5);
    assert(a[0] == 5);
    assert(a[1] == 4);
    assert(a[2] == 3);
    assert(a[3] == 1);
    assert(a[4] == 6);

    a.remove(3);     // 5,4,3,6
    assert(a.length == 4);
    assert(a[0] == 5);
    assert(a[1] == 4);
    assert(a[2] == 3);
    assert(a[3] == 6);
}

/**************************************
 * While Barray is good for reusing a Barray's previous allocation,
 * it doesn't work if an element of the Barray is itself a Barray.
 * Rarray aims to fix that.
 */

struct Rarray(T)
{
    /*******************
     * Append an uninitialized element of T to array.
     * This leaves allocations used by T intact.
     * Returns:
     *  pointer to appended element
     */
    T* push()
    {
        const i = length;
        ++length;
        if (i < barray.length)
        {
             return &barray.array[i];
        }
        return barray.push();
    }

    ref inout(T) opIndex(size_t i) inout nothrow pure @nogc
    {
        debug if (i >= length) printf("i: %zd length: %zd\n", i, length);
        assert(i < length);
        return barray[i];
    }

    inout(T)[] opSlice() inout nothrow pure @nogc
    {
        return barray[0 .. length];
    }

    inout(T)[] opSlice(size_t a, size_t b) inout nothrow pure @nogc
    {
        assert(a <= b && b <= length);
        return barray[a .. b];
    }

    /**********************
     * Resets length of array to 0 without
     * free'ing the array memory. This
     * sets it up for re-using the memory.
     */
    void reset()
    {
        length = 0;
    }

    /******************
     * Release all memory used.
     */
    void dtor()
    {
        reset();
        barray.dtor();
    }

    alias opDollar = length;

    /* barray[0 .. barray.capacity] allocated length
     * barray[0 .. barray.length] initialized length
     * barray[0 .. length] in use length
     * 0 <= length <= barray.length <= barray.capacity
     */
    Barray!T barray;

    size_t length;      // <= barray.length
}
