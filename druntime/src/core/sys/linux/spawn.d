/**
 * D header file for the Linux extensions to spawn.h (glibc, Bionic, uClibc).
 *
 * Copyright: Copyright (C) 2026 by The D Language Foundation, All Rights Reserved
 * License:   $(LINK2 https://www.boost.org/LICENSE_1_0.txt, Boost License 1.0)
 * Source:    $(DRUNTIMESRC core/sys/linux/spawn.d)
 */
module core.sys.linux.spawn;

public import core.sys.posix.spawn;

version (linux):

// musl declares POSIX_SPAWN_USEVFORK in core.sys.posix.spawn.
version (CRuntime_Bionic)
{
    // Source: https://android.googlesource.com/platform/bionic.git/+/master/libc/include/spawn.h
    enum
    {
        /// Hint that the implementation may use `vfork`-style spawning
        POSIX_SPAWN_USEVFORK = 64,
    }
}
else version (CRuntime_UClibc)
{
    // Source: https://git.uclibc.org/uClibc/tree/include/spawn.h
    enum
    {
        /// Hint that the implementation may use `vfork`-style spawning
        POSIX_SPAWN_USEVFORK = 0x40,
    }
}
// CRuntime_Glibc alone would also match GNU/Hurd, which lacks the Linux
// specific declarations from bits/spawn_ext.h, hence the `version (linux)`.
else version (CRuntime_Glibc)
{
    extern(C):
    nothrow:
    @nogc:

    // Sources (glibc, current master):
    // https://sourceware.org/git/?p=glibc.git;a=blob;f=posix/spawn.h;hb=HEAD
    // https://sourceware.org/git/?p=glibc.git;a=blob;f=sysdeps/unix/sysv/linux/bits/spawn_ext.h;hb=HEAD
    //
    // These are the declarations that glibc exposes only under `__USE_GNU` or
    // `__USE_MISC`. They are not conditional on `_GNU_SOURCE`, which druntime
    // defines as `false`. `POSIX_SPAWN_SETSID` (POSIX.1-2024) is declared by
    // `core.sys.posix.spawn` and re-exported by this module.
    //
    // The versions given are those that introduced the symbol or flag
    // (see glibc's NEWS and the `Versions` files). Declaring a function does not
    // create a link-time dependency until it is called or its address is taken.

    enum
    {
        /// Hint that the implementation may use `vfork`-style spawning (glibc 2.3.4)
        POSIX_SPAWN_USEVFORK = 0x40,
        /// Place the child in the cgroup (v2) set with
        /// `posix_spawnattr_setcgroup_np` (glibc 2.39)
        POSIX_SPAWN_SETCGROUP = 0x100,
    }

    /// Change the working directory of the child to `path` (glibc 2.29)
    int posix_spawn_file_actions_addchdir_np(posix_spawn_file_actions_t* file_actions,
                                             const char* path);

    /// Change the working directory of the child to the directory open on `fd` (glibc 2.29)
    int posix_spawn_file_actions_addfchdir_np(posix_spawn_file_actions_t* file_actions,
                                              int fd);

    /// Close all file descriptors greater than or equal to `from` in the child (glibc 2.34)
    int posix_spawn_file_actions_addclosefrom_np(posix_spawn_file_actions_t* file_actions,
                                                 int from);

    /// Make the foreground process group of the terminal open on `tcfd` the
    /// process group of the child (glibc 2.35)
    int posix_spawn_file_actions_addtcsetpgrp_np(posix_spawn_file_actions_t* file_actions,
                                                 int tcfd);

    /// Get the cgroup (v2) file descriptor from the attributes (glibc 2.39)
    int posix_spawnattr_getcgroup_np(const posix_spawnattr_t* attr, int* cgroup);

    /// Set the cgroup (v2) file descriptor in the attributes, used with
    /// `POSIX_SPAWN_SETCGROUP` (glibc 2.39)
    int posix_spawnattr_setcgroup_np(posix_spawnattr_t* attr, int cgroup);

    /// Like `posix_spawn`, but returns a PID file descriptor in `*pidfd` (if
    /// non-null) instead of a process ID (glibc 2.39)
    int pidfd_spawn(int* pidfd, const char* path,
                    const posix_spawn_file_actions_t* file_actions,
                    const posix_spawnattr_t* attrp,
                    const char** argv, const char** envp);

    /// Like `pidfd_spawn`, but searches for `file` in `PATH` (glibc 2.39).
    /// Unlike `pidfd_spawn`, `pidfd` must not be null (glibc marks it `nonnull`).
    int pidfd_spawnp(int* pidfd, const char* file,
                     const posix_spawn_file_actions_t* file_actions,
                     const posix_spawnattr_t* attrp,
                     const char** argv, const char** envp);
}
