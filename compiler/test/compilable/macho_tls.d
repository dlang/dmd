// https://github.com/dlang/dmd/issues/24890
// REQUIRED_ARGS: -marm64 -os=osx
// DISABLED: win32

// The thread-local initializer name exceeds the Mach-O writer's stack buffer.
enum char[1024] longName = 'a';
pragma(mangle, longName[]) int longTLS = 1;
