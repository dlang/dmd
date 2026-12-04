/**
 * D header file for GNU/Linux
 *
 * Authors: Martin Nowak
 */
module core.sys.linux.sys.mman;

version (linux):
extern (C):
nothrow:
@nogc:

version (ARM)     version = ARM_Any;
version (AArch64) version = ARM_Any;
version (HPPA)    version = HPPA_Any;
version (HPPA64)  version = HPPA_Any;
version (MIPS32)  version = MIPS_Any;
version (MIPS64)  version = MIPS_Any;
version (PPC)     version = PPC_Any;
version (PPC64)   version = PPC_Any;
version (RISCV32) version = RISCV_Any;
version (RISCV64) version = RISCV_Any;
version (S390)    version = IBMZ_Any;
version (SPARC)   version = SPARC_Any;
version (SPARC64) version = SPARC_Any;
version (SystemZ) version = IBMZ_Any;
version (X86)     version = X86_Any;
version (X86_64)  version = X86_Any;

public import core.sys.posix.sys.mman;
import core.sys.linux.config;

//
// Linux specific protection flags.
//

/*
Defined in core.sys.posix.sys.mman
PROT_NONE
PROT_READ
PROT_WRITE
PROT_EXEC
*/

// Flags shared between architectures.
enum PROT_GROWSDOWN = 0x01000000;
enum PROT_GROWSUP   = 0x02000000;

version (AArch64)
{
    enum PROT_BTI = 0x10;
    enum PROT_MTE = 0x20;
}
else version (PPC_Any)
{
    enum PROT_SAO = 0x10;
}

//
// Linux specific memory mapping flags.
//

/*
Defined in core.sys.posix.sys.mman
MAP_SHARED
MAP_PRIVATE
MAP_FIXED
MAP_FAILED
MAP_ANON
*/

// Flags shared between architectures.
enum MAP_ANONYMOUS       = MAP_ANON;
enum MAP_FILE            = 0;
enum MAP_SHARED_VALIDATE = 0x03;
enum MAP_DROPPABLE       = 0x08;
// https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/alpha/bits/mman.h
version (Alpha)
{
    enum
    {
        MAP_FIXED      = 0x100, // This should be fixed in posix/sys/mman.d
        MAP_GROWSDOWN  = 0x01000,
        MAP_DENYWRITE  = 0x02000,
        MAP_EXECUTABLE = 0x04000,
        MAP_LOCKED     = 0x08000,
        MAP_NORESERVE  = 0x10000,
        MAP_POPULATE   = 0x20000,
        MAP_NONBLOCK   = 0x40000,
        MAP_STACK      = 0x80000,
        MAP_HUGETLB    = 0x100000,
        MAP_FIXED_NOREPLACE	= 0x200000
    }
}
// aarch https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/aarch64/bits/mman.h
// arm generic https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/bits/mman.h
else version (ARM_Any)
{
    enum
    {
        MAP_GROWSDOWN  = 0x00100,
        MAP_DENYWRITE  = 0x00800,
        MAP_EXECUTABLE = 0x01000,
        MAP_LOCKED     = 0x02000,
        MAP_NORESERVE  = 0x04000,
        MAP_POPULATE   = 0x08000,
        MAP_NONBLOCK   = 0x10000,
        MAP_STACK      = 0x20000,
        MAP_HUGETLB    = 0x40000,
        MAP_SYNC       = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000
    }
}
// https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/hppa/bits/mman.h
else version (HPPA_Any)
{
    // glibc removed it in 2023-06-05
    // https://sourceware.org/git/?p=glibc.git;a=commit;h=be9b883ddd12acd2baa517fd1b5b8c8be22f733a
    // https://github.com/torvalds/linux/commit/41f563ab3c33698bdfc3403c7c2e6c94e73681e4
    deprecated("MAP_VARIABLE has no effect and has been removed from linux.")
    enum MAP_VARIABLE = 0;

    enum
    {
        MAP_FIXED      = 0x04, // This should be fixed in posix/sys/mman.d
        MAP_DENYWRITE  = 0x0800,
        MAP_EXECUTABLE = 0x1000,
        MAP_LOCKED     = 0x2000,
        MAP_NORESERVE  = 0x4000,
        MAP_GROWSDOWN  = 0x8000,
        MAP_POPULATE   = 0x10000,
        MAP_NONBLOCK   = 0x20000,
        MAP_STACK      = 0x40000,
        MAP_HUGETLB    = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000
    }
}
else version (IA64)
{
    enum
    {
        MAP_GROWSDOWN  = 0x00100,
        MAP_GROWSUP    = 0x00200,
        MAP_DENYWRITE  = 0x00800,
        MAP_EXECUTABLE = 0x01000,
        MAP_LOCKED     = 0x02000,
        MAP_NORESERVE  = 0x04000,
        MAP_POPULATE   = 0x08000,
        MAP_NONBLOCK   = 0x10000,
        MAP_STACK      = 0x20000,
        MAP_HUGETLB    = 0x40000,
        MAP_SYNC       = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000
    }
}
// Generic https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/bits/mman.h
else version (IBMZ_Any)
{
    enum
    {
        MAP_GROWSDOWN  = 0x00100,
        MAP_DENYWRITE  = 0x00800,
        MAP_EXECUTABLE = 0x01000,
        MAP_LOCKED     = 0x02000,
        MAP_NORESERVE  = 0x04000,
        MAP_POPULATE   = 0x08000,
        MAP_NONBLOCK   = 0x10000,
        MAP_STACK      = 0x20000,
        MAP_HUGETLB    = 0x40000,
        MAP_SYNC       = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000
    }
}
// Generic https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/bits/mman.h
else version (LoongArch64)
{
    enum
    {
        MAP_GROWSDOWN  = 0x00100,
        MAP_DENYWRITE  = 0x00800,
        MAP_EXECUTABLE = 0x01000,
        MAP_LOCKED     = 0x02000,
        MAP_NORESERVE  = 0x04000,
        MAP_POPULATE   = 0x08000,
        MAP_NONBLOCK   = 0x10000,
        MAP_STACK      = 0x20000,
        MAP_HUGETLB    = 0x40000,
        MAP_SYNC       = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000
    }
}
// Generic https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/bits/mman.h
else version (M68K)
{
    enum
    {
        MAP_GROWSDOWN  = 0x00100,
        MAP_DENYWRITE  = 0x00800,
        MAP_EXECUTABLE = 0x01000,
        MAP_LOCKED     = 0x02000,
        MAP_NORESERVE  = 0x04000,
        MAP_POPULATE   = 0x08000,
        MAP_NONBLOCK   = 0x10000,
        MAP_STACK      = 0x20000,
        MAP_HUGETLB    = 0x40000,
        MAP_SYNC       = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000
    }
}
// https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/mips/bits/mman.h
else version (MIPS_Any)
{
    enum
    {
        MAP_RENAME = MAP_ANONYMOUS,
        MAP_NORESERVE  = 0x0400,
        MAP_GROWSDOWN  = 0x1000,
        MAP_DENYWRITE  = 0x2000,
        MAP_EXECUTABLE = 0x4000,
        MAP_LOCKED     = 0x8000,
        MAP_POPULATE   = 0x10000,
        MAP_NONBLOCK   = 0x20000,
        MAP_STACK      = 0x40000,
        MAP_HUGETLB    = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000
    }
}
// https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/powerpc/bits/mman.h
else version (PPC_Any)
{
    enum
    {
        MAP_NORESERVE  = 0x00040,
        MAP_LOCKED     = 0x00080,
        MAP_GROWSDOWN  = 0x00100,
        MAP_DENYWRITE  = 0x00800,
        MAP_EXECUTABLE = 0x01000,
        MAP_POPULATE   = 0x08000,
        MAP_NONBLOCK   = 0x10000,
        MAP_STACK      = 0x20000,
        MAP_HUGETLB    = 0x40000,
        MAP_SYNC       = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000
    }
}
// Generic https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/bits/mman.h
else version (RISCV_Any)
{
    enum
    {
        MAP_GROWSDOWN  = 0x00100,
        MAP_DENYWRITE  = 0x00800,
        MAP_EXECUTABLE = 0x01000,
        MAP_LOCKED     = 0x02000,
        MAP_NORESERVE  = 0x04000,
        MAP_POPULATE   = 0x08000,
        MAP_NONBLOCK   = 0x10000,
        MAP_STACK      = 0x20000,
        MAP_HUGETLB    = 0x40000,
        MAP_SYNC       = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000
    }
}
// Generic https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/bits/mman.h
else version (SH)
{
    enum
    {
        MAP_GROWSDOWN  = 0x00100,
        MAP_DENYWRITE  = 0x00800,
        MAP_EXECUTABLE = 0x01000,
        MAP_LOCKED     = 0x02000,
        MAP_NORESERVE  = 0x04000,
        MAP_POPULATE   = 0x08000,
        MAP_NONBLOCK   = 0x10000,
        MAP_STACK      = 0x20000,
        MAP_HUGETLB    = 0x40000,
        MAP_SYNC       = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000
    }
}
// https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/sparc/bits/mman.h
else version (SPARC_Any)
{
    enum
    {
        MAP_RENAME     = MAP_ANONYMOUS,
        MAP_NORESERVE  = 0x0040,
        MAP_LOCKED     = 0x0100,
        MAP_GROWSDOWN  = 0x0200,
        MAP_DENYWRITE  = 0x0800,
        MAP_EXECUTABLE = 0x1000,
        MAP_POPULATE   = 0x8000,
        MAP_NONBLOCK   = 0x10000,
        MAP_STACK      = 0x20000,
        MAP_HUGETLB    = 0x40000,
        MAP_SYNC       = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000,
        _MAP_NEW            = 0x80000000
    }
}
// https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/x86/bits/mman.h
else version (X86_Any)
{
    enum
    {
        MAP_32BIT      = 0x40,
        MAP_ABOVE4G    = 0x80, // DEV NOTE: glibc and linux only.
        MAP_GROWSDOWN  = 0x00100,
        MAP_DENYWRITE  = 0x00800,
        MAP_EXECUTABLE = 0x01000,
        MAP_LOCKED     = 0x02000,
        MAP_NORESERVE  = 0x04000,
        MAP_POPULATE   = 0x08000,
        MAP_NONBLOCK   = 0x10000,
        MAP_STACK      = 0x20000,
        MAP_HUGETLB    = 0x40000,
        MAP_SYNC       = 0x80000,
        MAP_FIXED_NOREPLACE = 0x100000
    }
}
else
{
    static assert(0, "unimplemented");
}

version (HPPA_Any)
{
    enum MAP_TYPE = 0x2b;
}
else
{
    enum MAP_TYPE = 0x0f;
}

//
// Predefined page sizes for use with MAP_HUGETLB.
//

enum MAP_HUGE_SHIFT = 26;
enum MAP_HUGE_MASK  = 0x3f;
enum
{
    MAP_HUGE_16KB  = (14 << MAP_HUGE_SHIFT),
    MAP_HUGE_64KB  = (16 << MAP_HUGE_SHIFT),
    MAP_HUGE_512KB = (19 << MAP_HUGE_SHIFT),
    MAP_HUGE_1MB   = (20 << MAP_HUGE_SHIFT),
    MAP_HUGE_2MB   = (21 << MAP_HUGE_SHIFT),
    MAP_HUGE_8MB   = (23 << MAP_HUGE_SHIFT),
    MAP_HUGE_16MB  = (24 << MAP_HUGE_SHIFT),
    MAP_HUGE_32MB  = (25 << MAP_HUGE_SHIFT),
    MAP_HUGE_256MB = (28 << MAP_HUGE_SHIFT),
    MAP_HUGE_512MB = (29 << MAP_HUGE_SHIFT),
    MAP_HUGE_1GB   = (30 << MAP_HUGE_SHIFT),
    MAP_HUGE_2GB   = (31 << MAP_HUGE_SHIFT),
    MAP_HUGE_16GB  = (34 << MAP_HUGE_SHIFT) // DEV NOTE: Gotta remove the U to get the right value.
}

//
// Linux specific memory locking flags.
//

/*
Defined in core.sys.posix.sys.mman
MCL_CURRENT
MCL_FUTURE
*/

version (Alpha)
{
    enum MCL_ONFAULT = 32768;
}
else version (PPC_Any)
{
    enum MCL_ONFAULT = 0x8000;
}
else version (SPARC_Any)
{
    enum MCL_ONFAULT = 0x8000;
}
else
{
    enum MCL_ONFAULT = 4;
}

//
// Linux virtual memory remaping flags.
//

enum
{
    MREMAP_MAYMOVE   = 1,
    MREMAP_FIXED     = 2,
    MREMAP_DONTUNMAP = 4
}

//
// Linux memory advice flags.
//

// Flags shared between architectures.
enum
{
    MADV_NORMAL          = 0,
    MADV_RANDOM          = 1,
    MADV_SEQUENTIAL      = 2,
    MADV_WILLNEED        = 3,
    MADV_FREE            = 8,
    MADV_REMOVE          = 9,
    MADV_DONTFORK        = 10,
    MADV_DOFORK          = 11,
    MADV_MERGEABLE       = 12,
    MADV_UNMERGEABLE     = 13,
    MADV_HUGEPAGE        = 14,
    MADV_NOHUGEPAGE      = 15,
    MADV_DONTDUMP        = 16,
    MADV_DODUMP          = 17,
    MADV_WIPEONFORK      = 18,
    MADV_KEEPONFORK      = 19,
    MADV_COLD            = 20,
    MADV_PAGEOUT         = 21,
    MADV_POPULATE_READ   = 22,
    MADV_POPULATE_WRITE  = 23,
    MADV_DONTNEED_LOCKED = 24,
    MADV_COLLAPSE        = 25,
    MADV_HWPOISON        = 100,
    MADV_GUARD_INSTALL   = 102, // DEV NOTE: glibc and linux only.
    MADV_GUARD_REMOVE    = 103  // DEV NOTE: glibc and linux only.
}

version (Alpha)
{
    enum MADV_DONTNEED = 6;
}
else
{
    enum MADV_DONTNEED = 4; // DEV NOTE: musl and linux only.
}

version (Alpha)
{
}
else version (MIPS_Any)
{
}
else
{
    enum MADV_SOFT_OFFLINE = 101; // DEV NOTE: musl and linux only.
}

version (HPPA_Any)
{
    // Support was removed from glibc on Nov 21, 2017
    // https://sourceware.org/git/?p=glibc.git;a=commit;h=922bb78c0c074aaeaa9f0312195b717674ed7430
    // https://github.com/torvalds/linux/commit/42593e70004d13baf9f1587aed13911cac01cfd9
    deprecated("MADV_SPACEAVAIL, MADV_VPS_PURGE and MADV_VPS_INHERIT have " ~
               "been removed from glibc and the linux kernel.")
    enum
    {
        MADV_SPACEAVAIL  = 5,
        MADV_VPS_PURGE   = 6,
        MADV_VPS_INHERIT = 7
    }
}

//
// Shadow stack flags.
//

version (X86_64)
{
    enum SHADOW_STACK_SET_TOKEN = 0x1;
}

//
// Linux specific functions.
//

// http://sourceware.org/git/?p=glibc.git;a=blob;f=misc/sys/mman.h
// in core.sys.posix.sys.mman
// static if (__USE_LARGEFILE64) void* mmap64(void*, size_t, int, int, int, off_t);
// static if (__USE_FILE_OFFSET64)
//     alias mmap64 mmap;
// else
//     void* mmap(void*, size_t, int, int, int, off_t);
// int munmap(void*, size_t);
// int mprotect(void *__addr, size_t __len, int __prot);
// int msync(void *__addr, size_t __len, int __flags);
int madvise(void *__addr, size_t __len, int __advice);
// static if (_XOPEN_SOURCE >= 600) int posix_madvise(void *__addr, size_t __len, int __advice);
// int mlock(const(void) *__addr, size_t __len);
// int munlock(const(void) *__addr, size_t __len);
// int mlockall(int __flags);
// int munlockall();
int mincore(void *__start, size_t __len, ubyte *__vec);
void *mremap(void *__addr, size_t __old_len, size_t __new_len, int __flags, ...);
int remap_file_pages(void *__start, size_t __size, int __prot, size_t __pgoff, int __flags);
// int shm_open(in char *__name, int __oflag, mode_t __mode);
// int shm_unlink(in char *__name);
