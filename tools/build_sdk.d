// DMD SDK build script.
//
// Repository layout (only the dmd repo itself is required; the rest are
// optional checkouts and are skipped when absent):
//   <root>/                    dmd repo (VERSION, compiler/src, druntime, spec)
//   <root>/phobos/             phobos checkout (skip phobos library/docs if absent)
//   <root>/dtools/             dtools checkout (skip tools if absent)
//   <root>/dub/                dub checkout (skip dub if absent)
//   <root>/dlang.org/          dlang.org checkout (skip docs if absent; spec/ also required)
//   <root>/installer/          installer checkout (README/license/html extras and
//                              pinned Windows toolchain asset recipes)
//
// Compile from the repository root:
//   dmd tools/build_sdk.d -of=generated/build-sdk.exe
//   (the -of path must be absolute: dmd mangles a relative path with a
//    directory component into an empty basename, linking .obj -> .exe)
// Run with:
//   generated/build-sdk.exe [--dcompiler=dmd] [--cc=cc]
//                           [--root=DIR] [--force]
//
// Produces a shippable SDK in generated/build_sdk/, laid out like an official
// dmd release (<os>/<bin64|bin>, <os>/<lib64|lib>, src/dmd, src/druntime,
// src/phobos):
//   1. dmd       -> generated/build_sdk/<os>/bin64/dmd[.exe]
//   2. druntime  -> generated/build_sdk/<os>/lib64/druntime library
//                   and generated/build_sdk/src/druntime/import/
//   3. phobos    -> generated/build_sdk/<os>/lib64/phobos library
//   4. config    -> generated/build_sdk/<os>/bin64/sc.ini (Windows) or
//                   dmd.conf (POSIX)
//   5. dtools    -> generated/build_sdk/<os>/bin64/ (rdmd, ddemangle,
//                   dustmite, ...)
//   6. dub       -> generated/build_sdk/<os>/bin64/dub (built from dub repo)
//   7. assets    -> Windows lld-link, curl and MinGW libraries, matching the
//                   pinned prebuilt artifacts used by the installer
//   8. sources   -> generated/build_sdk/src/{dmd,druntime,phobos}
//   9. validate  -> compile and run a small program against the built SDK
//
// Build scaffolding lives in generated/build_sdk/_build/ and is removed after
// a successful build. Stamps for unchanged components live in
// generated/build_sdk_stamps/ (use --force to rebuild everything).
// generated/build_sdk/ is separate from the output directories used by
// compiler/src/build.d and the component Makefiles.
//
// dmd is built without optimization flags; a non-optimized host dmd builds the
// compiler an order of magnitude faster than an -O build.

import core.stdc.stdlib : exit;
import core.sync.mutex : Mutex;
import core.thread : Thread;
import core.time : dur, Duration, MonoTime;
import std.algorithm;
import std.array;
import std.conv : to;
import std.digest.sha : sha256Of;
import std.file : copy, dirEntries, exists, getSize, isFile, mkdirRecurse, read, readText, rename, remove, rmdirRecurse, SpanMode, timeLastModified, write;
import std.path : absolutePath, baseName, buildNormalizedPath, dirName, extension, pathSeparator;
import std.parallelism : parallel, defaultPoolThreads, totalCPUs;
import std.process : Config, environment, execute, kill, Pid, spawnProcess, tryWait, wait;
import std.stdio;
import std.string : replace, split, splitLines, strip, toLower;
import std.zip : ZipArchive;

// ---------------------------------------------------------------------------

__gshared string root;
string gen;
string cacheDir;
__gshared string scratch;
string hostDmd;
string hostCompilerKind;
string builtDmd;
string osName;
string model;
string modelFlag;
string osDir;
string binDirName;
string libDirName;
string binDir;
string libDir;
string[] targetModels;
__gshared string srcDir;
__gshared string importDir;
string objDir;
string toolsDir;
string cc;
bool force;
bool optimize;
string stampDir;
string selfExe;
bool docsOnlyMode;

__gshared Mutex spawnMutex;

shared static this() {
    spawnMutex = new Mutex;
}

// Executable suffix of the host platform (Windows: ".exe", POSIX: "").
string exeSuffix() {
    version (Windows) return ".exe";
    else return "";
}

string detectOS() {
    version (Windows) return "windows";
    else version (OSX) return "osx";
    else version (linux) return "linux";
    else version (FreeBSD) return "freebsd";
    else version (OpenBSD) return "openbsd";
    else version (NetBSD) return "netbsd";
    else version (DragonFlyBSD) return "dragonflybsd";
    else version (Solaris) return "solaris";
    else version (Hurd) return "hurd";
    else static assert(0, "Unrecognized or unsupported OS.");
}

string detectModel() {
    version (D_LP64)
        return "64";
    else
    {
        version (Windows)
        {
            import core.sys.windows.winbase : GetCurrentProcess, IsWow64Process;
            int is64;
            if (IsWow64Process(GetCurrentProcess(), &is64))
                return is64 ? "64" : "32";
        }
        else
        {
            auto r = execute(["uname", "-m"]);
            if (r.output.strip == "x86_64" || r.output.strip == "aarch64" ||
                r.output.strip == "arm64" || r.output.strip == "amd64")
                return "64";
            return "32";
        }
        return "64";
    }
}

string findOnPath(string name) {
    if (exists(name))
        return isFile(name) ? absolutePath(name) : "";
    string suffix = exeSuffix();
    foreach (dir; environment.get("PATH", "").split(pathSeparator))
    {
        if (dir.length == 0)
            continue;
        string candidate = buildNormalizedPath(dir, name);
        if (exists(candidate) && isFile(candidate))
            return candidate;
        if (suffix.length > 0 && !name.endsWith(suffix))
        {
            candidate ~= suffix;
            if (exists(candidate) && isFile(candidate))
                return candidate;
        }
    }
    return "";
}

string compilerKind(string compilerPath) {
    string name = baseName(compilerPath).toLower;
    if (name.startsWith("ldc") || name.startsWith("ldmd"))
        return "ldc";
    if (name.startsWith("gdc"))
        return "gdc";
    return "dmd";
}

string[] hostDmdOptFlags() {
    if (!optimize)
        return [];
    switch (hostCompilerKind) {
        case "ldc":
            return ["-O3", "-flto=full", "-defaultlib=druntime-ldc-lto"];
        case "gdc":
            return ["-O3", "-flto"];
        default:
            return ["-O", "-inline", "-release"];
    }
}

string[] builtDmdOptFlags() {
    return optimize ? ["-O", "-inline", "-release"] : [];
}

string findCCompiler() {
    auto envCc = environment.get("CC", "");
    if (envCc.length > 0)
        return envCc;
    foreach (name; ["cc", "clang", "gcc"])
    {
        auto found = findOnPath(name);
        if (found.length > 0)
            return found;
    }
    version (Windows)
        return "cl.exe";
    else
        return "cc";
}

// ---------------------------------------------------------------------------
// Process execution (same model as Cail's build_sdk.d: execute with a null
// environment and Config.none, unbounded output, explicit working directory).

void step(string s) {
    writeln("== " ~ s);
    stdout.flush();
    try {
        auto f = File(buildNormalizedPath(scratch, "_build_phase.txt"), "w");
        scope (exit) f.close();
        f.write(s, "\n");
    } catch (Exception e) {
        // Diagnostics must never be the thing that fails the build.
    }
}

void writeFile(string path, string content) {
    mkdirRecurse(dirName(path));
    auto f = File(path, "w");
    f.write(content);
    f.close();
}

string hexDigest(const(ubyte)[] data) {
    enum digits = "0123456789abcdef";
    char[] result;
    foreach (b; data) {
        result ~= digits[b >> 4];
        result ~= digits[b & 0x0f];
    }
    return result.idup;
}

string fileMeta(string path) {
    if (!exists(path))
        return "missing";
    return to!string(getSize(path)) ~ ":" ~ to!string(timeLastModified(path));
}

string pathSignature(string[] salts, string[] dirs, string[] files = null) {
    auto app = appender!string();
    foreach (s; salts) {
        app.put("S:");
        app.put(s);
        app.put("\n");
    }
    if (selfExe.length > 0 && exists(selfExe)) {
        app.put("X:");
        app.put(fileMeta(selfExe));
        app.put("\n");
    }
    foreach (f; files) {
        app.put("F:");
        app.put(f);
        app.put(":");
        app.put(fileMeta(f));
        app.put("\n");
    }
    foreach (dir; dirs) {
        app.put("D:");
        app.put(dir);
        app.put("\n");
        if (!exists(dir)) {
            app.put("missing\n");
            continue;
        }
        string abs = absolutePath(dir);
        string[] rels;
        foreach (entry; dirEntries(abs, SpanMode.depth, false)) {
            if (entry.isDir)
                continue;
            string rel = entry.name[abs.length .. $].replace("\\", "/");
            while (rel.length > 0 && rel[0] == '/')
                rel = rel[1 .. $];
            if (rel == ".git" || rel.startsWith(".git/") || rel.canFind("/.git/"))
                continue;
            rels ~= rel;
        }
        rels.sort();
        foreach (rel; rels) {
            string full = buildNormalizedPath(abs, rel);
            app.put(rel);
            app.put(":");
            app.put(fileMeta(full));
            app.put("\n");
        }
    }
    auto digest = sha256Of(app.data);
    return hexDigest(digest[]);
}

bool upToDate(string name, string signature, string[] outputs) {
    if (force)
        return false;
    foreach (o; outputs) {
        if (!exists(o))
            return false;
    }
    string path = buildNormalizedPath(stampDir, name ~ ".stamp");
    if (!exists(path))
        return false;
    try {
        return readText(path).strip == signature;
    } catch (Exception e) {
        return false;
    }
}

void recordStamp(string name, string signature) {
    writeFile(buildNormalizedPath(stampDir, name ~ ".stamp"), signature ~ "\n");
}

void clearStamp(string name) {
    string path = buildNormalizedPath(stampDir, name ~ ".stamp");
    if (exists(path))
        remove(path);
}

int runOrDie(string[] cmd, string cwd = "") {
    return runOrDieEnv(cmd, null, cwd);
}

int runOrDieEnv(string[] cmd, string[string] env, string cwd = "") {
    writeln("  $ " ~ cmd.join(" "));
    auto r = env !is null
        ? execute(cmd, env, Config.none, size_t.max, cwd.length > 0 ? cwd : null)
        : cwd.length > 0 ? execute(cmd, null, Config.none, size_t.max, cwd) : execute(cmd);
    if (r.status != 0) {
        if (r.output.length > 0) writeln(r.output.strip());
        die(cmd[0] ~ " failed (exit " ~ to!string(r.status) ~ ")");
    }
    return r.status;
}

uint parallelSeq;

void runOrDieParallel(string[][] cmds, string cwd) {
    if (cmds.length == 0)
        return;
    uint cores = cast(uint) totalCPUs;
    size_t maxJobs = targetModels.length > 1 && cores > 1 ? cores / 2 : cores;
    if (maxJobs < 1)
        maxJobs = 1;
    if (cmds.length <= 16) {
        foreach (cmd; cmds)
            writeln("  $ " ~ cmd.join(" "));
    } else {
        writeln("  $ " ~ to!string(cmds.length) ~ " commands");
    }
    stdout.flush();
    struct Running {
        Pid pid;
        string log;
    }
    Running[] running;
    size_t next;
    bool failed;
    while (next < cmds.length || running.length > 0) {
        while (next < cmds.length && running.length < maxJobs) {
            string[] cmd = cmds[next];
            string logPath = buildNormalizedPath(scratch,
                "parallel_" ~ (model.length > 0 ? model : "x") ~ "_" ~
                to!string(parallelSeq++) ~ ".log");
            auto logFile = File(logPath, "wb");
            Pid pid;
            try {
                synchronized (spawnMutex) {
                    pid = spawnProcess(cmd, std.stdio.stdin, logFile, logFile, null,
                        Config.none, cwd.length > 0 ? cwd : null);
                }
            } catch (Exception e) {
                logFile.close();
                die("failed to start " ~ cmd[0] ~ ": " ~ e.msg);
            }
            logFile.close();
            running ~= Running(pid, logPath);
            next++;
        }
        bool progressed;
        for (size_t i = 0; i < running.length;) {
            bool terminated;
            int status;
            try {
                auto r = tryWait(running[i].pid);
                terminated = r.terminated;
                status = r.status;
            } catch (Exception e) {
                terminated = true;
                status = -1;
            }
            if (!terminated) {
                i++;
                continue;
            }
            if (status != 0) {
                failed = true;
                if (exists(running[i].log)) {
                    auto text = readText(running[i].log);
                    if (text.length > 0)
                        writeln(text.strip);
                }
            }
            running[i] = running[$ - 1];
            running.length = running.length - 1;
            progressed = true;
        }
        if (!progressed && running.length > 0)
            Thread.sleep(dur!"msecs"(10));
    }
    if (failed)
        die(cmds[0][0] ~ " failed");
}

int runCapture(string[] cmd, out string output, string cwd = "") {
    auto r = cwd.length > 0 ? execute(cmd, null, Config.none, size_t.max, cwd) : execute(cmd);
    output = r.output;
    return r.status;
}

// A child's exit status for "killed by the timeout", distinct from any real code.
enum Timeout = 124;

// A bounded runCapture: spawn a child, wait for it, and kill it if it outlives
// `limit`. The killer sleeps in slices and checks a completion flag rather than
// sleeping the whole limit, so druntime's thread join at process exit stays
// bounded to one slice.
int runCaptureBounded(string[] cmd, out string output, string cwd, Duration limit) {
    enum Slice = dur!"msecs"(200);
    static uint seq;
    string outFile = buildNormalizedPath(scratch, "_build_run_" ~ to!string(seq++) ~ ".txt");
    Pid pid;
    auto outF = File(outFile, "wb");
    try {
        pid = spawnProcess(cmd, std.stdio.stdin, outF, outF, null, Config.none, cwd);
    } catch (Exception exception) {
        outF.close();
        output = exception.msg;
        return -1;
    }
    outF.close();
    bool done = false;
    auto killer = new Thread({
        auto deadline = MonoTime.currTime + limit;
        while (!done && MonoTime.currTime < deadline) {
            Thread.sleep(Slice);
        }
        if (!done) { try { kill(pid); } catch (Exception e) {} }
    });
    auto start = MonoTime.currTime;
    killer.start();
    int result = -1;
    try { result = wait(pid); } catch (Exception e) { result = -1; }
    done = true;
    bool timedOut = MonoTime.currTime - start >= limit;
    try { output = timedOut ? "*** TIMEOUT after " ~ to!string(limit.total!"seconds") ~ "s ***"
                            : readText(outFile); } catch (Exception e) { output = ""; }
    try { remove(outFile); } catch (Exception e) {}
    return timedOut ? Timeout : result;
}

void die(string msg) {
    writeln("error: " ~ msg);
    stdout.flush();
    exit(1);
}

// ---------------------------------------------------------------------------
// File helpers.

void copyTree(string source, string destination) {
    mkdirRecurse(destination);
    foreach (entry; dirEntries(source, SpanMode.shallow, false)) {
        string target = buildNormalizedPath(destination, baseName(entry.name));
        if (entry.isDir)
            copyTree(entry.name, target);
        else
            copy(entry.name, target);
    }
}

void publishTree(string source, string destination) {
    string temporary = destination ~ ".tmp";
    if (exists(temporary)) rmdirRecurse(temporary);
    copyTree(source, temporary);
    if (exists(destination)) rmdirRecurse(destination);
    rename(temporary, destination);
}

bool isSkippedSourceEntry(string name) {
    return name == ".git" || name == "generated" || name == "import";
}

void copyTreeExcept(string source, string destination) {
    mkdirRecurse(destination);
    foreach (entry; dirEntries(source, SpanMode.shallow, false)) {
        string name = baseName(entry.name);
        if (isSkippedSourceEntry(name))
            continue;
        string target = buildNormalizedPath(destination, name);
        if (entry.isDir)
            copyTreeExcept(entry.name, target);
        else
            copy(entry.name, target);
    }
}

void publishTreeExcept(string source, string destination) {
    string temporary = destination ~ ".tmp";
    if (exists(temporary)) rmdirRecurse(temporary);
    copyTreeExcept(source, temporary);
    if (exists(destination)) rmdirRecurse(destination);
    rename(temporary, destination);
}

void publishFile(string source, string destination) {
    mkdirRecurse(dirName(destination));
    string temporary = destination ~ ".tmp";
    copy(source, temporary);
    if (exists(destination)) remove(destination);
    rename(temporary, destination);
}

string[] collectFiles(string baseDir, string ext) {
    string absoluteBase = absolutePath(baseDir);
    string[] result;
    foreach (entry; dirEntries(absoluteBase, SpanMode.depth, false)) {
        if (entry.isDir)
            continue;
        if (!entry.name.endsWith(ext))
            continue;
        string rel = entry.name[absoluteBase.length .. $];
        while (rel.length > 0 && (rel[0] == '/' || rel[0] == '\\'))
            rel = rel[1 .. $];
        result ~= rel.replace("\\", "/");
    }
    result.sort();
    return result;
}

// Copy the runtime's public modules/headers into the generated import tree.
void copyImportFiles(string source, string destination) {
    foreach (entry; dirEntries(source, SpanMode.shallow, false)) {
        if (entry.isDir) {
            copyImportFiles(entry.name, buildNormalizedPath(destination, baseName(entry.name)));
            continue;
        }
        string ext = extension(entry.name);
        if (ext != ".d" && ext != ".di" && ext != ".h")
            continue;
        mkdirRecurse(destination);
        copy(entry.name, buildNormalizedPath(destination, baseName(entry.name)));
    }
}

void publishDruntimeImports(string druntimeSrc, string destination) {
    string temporary = destination ~ ".tmp";
    if (exists(temporary)) rmdirRecurse(temporary);
    mkdirRecurse(temporary);
    copyImportFiles(druntimeSrc, temporary);
    if (exists(destination)) rmdirRecurse(destination);
    rename(temporary, destination);
}

// ---------------------------------------------------------------------------
// Source discovery.

string[] dmdSources(string compilerSrc) {
    string dmdDir = buildNormalizedPath(compilerSrc, "dmd");
    string[] result;
    foreach (rel; collectFiles(dmdDir, ".d")) {
        string name = baseName(rel);
        if (name == "astbase.d" || name == "cxxfrontend.d" || name == "frontend.d")
            continue;
        result ~= "dmd/" ~ rel;
    }
    return result;
}

string[] druntimeSources(string druntimeDir) {
    string makSrc = buildNormalizedPath(druntimeDir, "mak", "SRCS");
    if (!exists(makSrc))
        return collectFiles(buildNormalizedPath(druntimeDir, "src"), ".d");

    string text = readText(makSrc).replace("\\", "/");
    string[] result;
    foreach (token; text.split()) {
        string t = token.strip;
        while (t.length > 0 && t[$ - 1] == '/')
            t = t[0 .. $ - 1];
        if (t.endsWith(".d"))
            result ~= t;
    }
    result.sort();
    return result;
}

string[] phobosSources(string phobosDir) {
    string[] result;
    foreach (sub; ["std", "etc"]) {
        string dir = buildNormalizedPath(phobosDir, sub);
        if (exists(dir))
            foreach (rel; collectFiles(dir, ".d"))
                result ~= sub ~ "/" ~ rel;
    }
    result.sort();
    return result;
}

string[] zlibSources(string phobosDir) {
    string dir = buildNormalizedPath(phobosDir, "etc", "c", "zlib");
    string[] result;
    foreach (entry; dirEntries(dir, SpanMode.shallow, false)) {
        if (!entry.isDir && entry.name.endsWith(".c"))
            result ~= baseName(entry.name);
    }
    result.sort();
    return result;
}

// ---------------------------------------------------------------------------
// Windows toolchain assets. These are prebuilt by the installer repo's
// build_lld.bat / build_curl.bat / build_mingw.bat workflows and downloaded
// from the same pinned locations create_dmd_release/build_all.d uses.

enum assetOtherBase = "https://downloads.dlang.org/other/";
enum assetLibCurlFile = "libcurl-8.23.0-WinSSL-zlib-x86-x64.zip";
enum assetLibCurlSha = "881c47b11c66d45ea20402977e80846adcaf6db564342651f8b5e9198cc98b84";
enum assetLld32File = "lld-link-9.0.0-seh.zip";
enum assetLld32Sha = "ffde2eb0e0410e6985bbbb44c200b21a2b2dd34d3f8c3411f5ca5beb7f67ba5b";
enum assetLld64File = "lld-link-9.0.0-seh-x64.zip";
enum assetLld64Sha = "c24f9b8daf7ec49c7bfb96d7c0de4e3ced76f9777114f7601bdd4185a2cc7338";
enum assetMingwFile = "mingw-libs-8.0.0.zip";
enum assetMingwSha = "8c1619234ca8370b742a08a30b13bf9bdb333f842ed0ea02cafe9054c68adc97";
enum assetMingwUrl = "https://github.com/dlang/installer/releases/download/mingw-libs-8.0.0/" ~ assetMingwFile;

version (Windows)
string sha256File(string path) {
    return hexDigest(sha256Of(cast(const(ubyte)[]) read(path))[]);
}

version (Windows)
string fetchAsset(string fileName, string url, string sha256) {
    import std.net.curl : download;
    string cached = buildNormalizedPath(cacheDir, fileName);
    if (exists(cached) && (sha256.length == 0 || sha256File(cached) == sha256))
        return cached;
    if (exists(cached))
        remove(cached);
    mkdirRecurse(cacheDir);
    string temporary = cached ~ ".part";
    if (exists(temporary))
        remove(temporary);
    try {
        download(url, temporary);
    } catch (Exception e) {
        die("failed to download " ~ fileName ~ ": " ~ e.msg);
    }
    string actual = sha256File(temporary);
    if (sha256.length > 0 && actual != sha256) {
        remove(temporary);
        die("checksum mismatch for " ~ fileName ~ ": expected " ~ sha256 ~
            ", got " ~ actual);
    }
    rename(temporary, cached);
    return cached;
}

version (Windows)
string zipMemberName(string name) {
    string n = name.replace("\\", "/");
    while (n.length > 0 && n[0] == '/')
        n = n[1 .. $];
    return n;
}

version (Windows)
void extractZipMember(string archive, string memberName, string destination) {
    scope za = new ZipArchive(read(archive));
    bool found;
    foreach (name, am; za.directory) {
        if (!am.expandedSize)
            continue;
        string n = zipMemberName(name);
        if (n != memberName && !n.endsWith("/" ~ memberName))
            continue;
        if (exists(destination))
            remove(destination);
        mkdirRecurse(dirName(destination));
        za.expand(am);
        write(destination, am.expandedData);
        found = true;
        break;
    }
    if (!found)
        die("archive " ~ archive ~ " has no " ~ memberName);
}

version (Windows)
void extractZipTree(string archive, string prefix, string destination) {
    string p = zipMemberName(prefix);
    if (!p.endsWith("/"))
        p ~= "/";
    if (exists(destination))
        rmdirRecurse(destination);
    mkdirRecurse(destination);
    scope za = new ZipArchive(read(archive));
    size_t count;
    foreach (name, am; za.directory) {
        if (!am.expandedSize)
            continue;
        string n = zipMemberName(name);
        if (!n.startsWith(p))
            continue;
        string rel = n[p.length .. $];
        if (rel.length == 0 || rel.endsWith("/"))
            continue;
        string outPath = buildNormalizedPath(destination, rel);
        mkdirRecurse(dirName(outPath));
        za.expand(am);
        write(outPath, am.expandedData);
        count++;
    }
    if (count == 0)
        die("archive " ~ archive ~ " has no tree " ~ p);
}

void prefetchToolchainAssets() {
    version (Windows) {
        fetchAsset(assetLibCurlFile, assetOtherBase ~ assetLibCurlFile, assetLibCurlSha);
        fetchAsset(assetLld32File, assetOtherBase ~ assetLld32File, assetLld32Sha);
        fetchAsset(assetLld64File, assetOtherBase ~ assetLld64File, assetLld64Sha);
        fetchAsset(assetMingwFile, assetMingwUrl, assetMingwSha);
    }
}

void installToolchainAssets() {
    version (Windows) {
        string lldFile = model == "64" ? assetLld64File : assetLld32File;
        string lldSha = model == "64" ? assetLld64Sha : assetLld32Sha;
        string archiveBin = model == "64" ? "bin64" : "bin";
        string archiveLib = model == "64" ? "lib64" : "lib32mscoff";

        string signature = pathSignature(
            ["assets", model, assetLibCurlFile, assetLibCurlSha, lldFile, lldSha,
             assetMingwFile, assetMingwSha],
            [], []);
        string stampName = "assets-" ~ model;
        string[] outputs = [
            buildNormalizedPath(binDir, "lld-link.exe"),
            buildNormalizedPath(binDir, "libcurl.dll"),
            buildNormalizedPath(binDir, "msvcr120.dll"),
            buildNormalizedPath(libDir, "curl.lib"),
            buildNormalizedPath(libDir, "mingw", "kernel32.lib"),
        ];
        if (upToDate(stampName, signature, outputs))
            return;

        clearStamp(stampName);
        string libcurl = fetchAsset(assetLibCurlFile,
            assetOtherBase ~ assetLibCurlFile, assetLibCurlSha);
        string lld = fetchAsset(lldFile, assetOtherBase ~ lldFile, lldSha);
        string mingw = fetchAsset(assetMingwFile, assetMingwUrl, assetMingwSha);

        extractZipMember(libcurl, "dmd2/windows/" ~ archiveBin ~ "/libcurl.dll",
            buildNormalizedPath(binDir, "libcurl.dll"));
        extractZipMember(libcurl, "dmd2/windows/" ~ archiveLib ~ "/curl.lib",
            buildNormalizedPath(libDir, "curl.lib"));
        extractZipMember(lld, "lld-link.exe",
            buildNormalizedPath(binDir, "lld-link.exe"));
        extractZipMember(mingw, "dmd2/windows/" ~ archiveBin ~ "/msvcr120.dll",
            buildNormalizedPath(binDir, "msvcr120.dll"));
        extractZipTree(mingw, "dmd2/windows/" ~ archiveLib ~ "/mingw",
            buildNormalizedPath(libDir, "mingw"));
        recordStamp(stampName, signature);
        writeln("installed Windows toolchain assets (" ~ model ~ ")");
    }
}

// ---------------------------------------------------------------------------
// Build stages.

void buildDmd() {
    string compilerSrc = exists(buildNormalizedPath(root, "compiler", "src", "dmd"))
        ? buildNormalizedPath(root, "compiler", "src")
        : buildNormalizedPath(root, "src");
    if (!exists(buildNormalizedPath(compilerSrc, "dmd")))
        die("dmd sources missing: " ~ buildNormalizedPath(compilerSrc, "dmd"));

    string resources = buildNormalizedPath(objDir, "dmd_resources");
    string versionPath = buildNormalizedPath(root, "VERSION");
    if (!exists(versionPath))
        die("VERSION file missing: " ~ versionPath);
    writeFile(buildNormalizedPath(resources, "VERSION"), readText(versionPath).strip);
    writeFile(buildNormalizedPath(resources, "SYSCONFDIR.imp"), "/etc");

    string resDir = buildNormalizedPath(compilerSrc, "dmd", "res");
    string[] sources = dmdSources(compilerSrc);

    string[] flags = ["-w", "-de", "-g", modelFlag, "-I.", "-J" ~ resources, "-J" ~ resDir]
        ~ hostDmdOptFlags();
    if (osName != "windows")
        flags ~= "-fPIC";
    else
        flags ~= "-L/STACK:16777216";

    string signature = pathSignature(
        ["dmd", model, optimize ? "opt" : "debug", hostCompilerKind],
        [buildNormalizedPath(compilerSrc, "dmd")],
        [versionPath, hostDmd]);

    string normalStamp = "dmd-" ~ model;
    bool needNormal = !upToDate(normalStamp, signature, [builtDmd]);
    string[] normalCmd;
    if (!needNormal) {
        writeln("up to date: dmd (" ~ model ~ ")");
    } else {
        clearStamp(normalStamp);
        if (exists(builtDmd))
            remove(builtDmd);
        normalCmd = [hostDmd, "-of=" ~ builtDmd,
            "-od=" ~ buildNormalizedPath(objDir, "dmd")] ~ flags ~ sources;
    }

    string unittestExe = buildNormalizedPath(binDir, "dmd-unittest" ~ exeSuffix());
    string versionFlag = hostCompilerKind == "ldc" ? "-d-version=" :
        hostCompilerKind == "gdc" ? "-fversion=" : "-version=";
    string[] unittestFlags = flags ~ [versionFlag ~ "NoMain", "-unittest",
        hostCompilerKind == "gdc" ? "-fmain" : "-main"];
    string unittestStamp = "dmd-unittest-" ~ model;
    bool needUnittest = !upToDate(unittestStamp, signature ~ "|unittest", [unittestExe]);
    string[] unittestCmd;
    if (!needUnittest) {
        writeln("up to date: dmd-unittest (" ~ model ~ ")");
    } else {
        clearStamp(unittestStamp);
        if (exists(unittestExe))
            remove(unittestExe);
        unittestCmd = [hostDmd, "-of=" ~ unittestExe,
            "-od=" ~ buildNormalizedPath(objDir, "dmd-unittest")] ~ unittestFlags ~ sources;
    }

    if (needNormal || needUnittest) {
        string[][] cmds;
        if (needNormal)
            cmds ~= normalCmd;
        if (needUnittest)
            cmds ~= unittestCmd;
        runOrDieParallel(cmds, compilerSrc);
        if (needNormal) {
            if (!exists(builtDmd))
                die("dmd build did not produce " ~ builtDmd);
            recordStamp(normalStamp, signature);
        }
        if (needUnittest) {
            if (!exists(unittestExe))
                die("dmd-unittest build did not produce " ~ unittestExe);
            recordStamp(unittestStamp, signature ~ "|unittest");
        }
    }

    installToolchainAssets();
}

void buildDruntime() {
    string druntimeDir = buildNormalizedPath(root, "druntime");
    string druntimeSrc = buildNormalizedPath(druntimeDir, "src");
    if (!exists(druntimeSrc))
        die("druntime sources missing: " ~ druntimeSrc);

    string druntimeObjDir = buildNormalizedPath(objDir, "druntime");
    string druntimeLib = buildNormalizedPath(libDir, osName == "windows" ? "druntime.lib" : "libdruntime.a");
    string druntimeUnittest = buildNormalizedPath(binDir, "druntime-unittest" ~ exeSuffix());

    string[] flags = ["-conf=", "-Isrc", "-I" ~ importDir, "-w", "-de", "-g",
        "-preview=dip1000", "-preview=nosharedaccess", "-preview=fieldwise",
        "-preview=dtorfields", modelFlag] ~ builtDmdOptFlags();
    if (osName != "windows")
        flags ~= "-fPIC";

    string signature = pathSignature(
        ["druntime", model, optimize ? "opt" : "debug"],
        [buildNormalizedPath(druntimeDir, "src")],
        [buildNormalizedPath(druntimeDir, "mak", "SRCS"), builtDmd]);
    string druntimeStamp = "druntime-" ~ model;
    string druntimeUnittestStamp = "druntime-unittest-" ~ model;
    bool needLib = !upToDate(druntimeStamp, signature, [druntimeLib, importDir]);
    bool needUnittest = !upToDate(druntimeUnittestStamp, signature ~ "|unittest",
        [druntimeUnittest]);
    if (!needLib)
        writeln("up to date: druntime (" ~ model ~ ")");
    if (!needUnittest)
        writeln("up to date: druntime-unittest (" ~ model ~ ")");
    if (!needLib && !needUnittest)
        return;

    if (needLib) {
        clearStamp(druntimeStamp);
        if (exists(druntimeLib))
            remove(druntimeLib);
    }
    if (needUnittest) {
        clearStamp(druntimeUnittestStamp);
        if (exists(druntimeUnittest))
            remove(druntimeUnittest);
    }

    string[] objects;

    // errno.c is compiled via ImportC with dmd on all platforms.
    string errnoObj = buildNormalizedPath(druntimeObjDir, "errno_c" ~ (osName == "windows" ? ".obj" : ".o"));
    runOrDie([builtDmd, "-c", "-of=" ~ errnoObj] ~ flags ~ ["-I.", "-P=-I.", "src/core/stdc/errno.c"], druntimeDir);
    objects ~= errnoObj;

    if (osName != "windows") {
        string objExt = ".o";
        string threadasmObj = buildNormalizedPath(druntimeObjDir, "threadasm" ~ objExt);
        string valgrindObj = buildNormalizedPath(druntimeObjDir, "valgrind" ~ objExt);
        string[] ccFlags = [modelFlag, "-fPIC", "-DHAVE_UNISTD_H"];
        if (optimize)
            ccFlags ~= "-O3";
        if (osName == "osx" && model == "64")
            ccFlags ~= "--target=x86_64-darwin-apple";
        runOrDie([cc, "-c"] ~ ccFlags ~ ["src/core/thread/fiber/switch_context_asm.S", "-o", threadasmObj], druntimeDir);
        runOrDie([cc, "-c"] ~ ccFlags ~ ["src/etc/valgrind/valgrind.c", "-o", valgrindObj], druntimeDir);
        objects ~= threadasmObj;
        objects ~= valgrindObj;
    }

    string[] sources = druntimeSources(druntimeDir);
    string[] libCmd = [builtDmd, "-lib", "-of=" ~ druntimeLib, "-od=" ~ druntimeObjDir]
        ~ flags ~ sources ~ objects;
    string[] unittestFlags = flags.filter!(f => f != "-inline").array
        ~ ["-version=CoreUnittest", "-unittest", "-checkaction=context"];
    string[] unittestCmd = [builtDmd, "-of=" ~ druntimeUnittest,
        "-od=" ~ buildNormalizedPath(objDir, "druntime-unittest")]
        ~ unittestFlags
        ~ [buildNormalizedPath(druntimeDir, "src", "test_runner.d")]
        ~ sources ~ objects
        ~ ["-defaultlib="]
        ~ (osName == "windows" ? ["user32.lib"] : ["-L-lpthread", "-L-lm"]);

    string[][] cmds;
    if (needLib)
        cmds ~= libCmd;
    if (needUnittest)
        cmds ~= unittestCmd;
    runOrDieParallel(cmds, druntimeDir);

    if (needLib) {
        if (!exists(druntimeLib))
            die("druntime build did not produce " ~ druntimeLib);
        recordStamp(druntimeStamp, signature);
    }
    if (needUnittest) {
        if (!exists(druntimeUnittest))
            die("druntime-unittest build did not produce " ~ druntimeUnittest);
        recordStamp(druntimeUnittestStamp, signature ~ "|unittest");
    }
}

void buildPhobos() {
    string phobosDir = buildNormalizedPath(root, "phobos");
    if (!exists(buildNormalizedPath(phobosDir, "std"))) {
        writeln("skipping phobos (not found at " ~ phobosDir ~ ")");
        return;
    }

    string phobosObjDir = buildNormalizedPath(objDir, "phobos");
    string druntimeLib = buildNormalizedPath(libDir, osName == "windows" ? "druntime.lib" : "libdruntime.a");
    string phobosLib = buildNormalizedPath(libDir, osName == "windows" ? "phobos.lib" : "libphobos2.a");
    string phobosUnittest = buildNormalizedPath(binDir, "phobos-unittest" ~ exeSuffix());

    if (!exists(druntimeLib))
        die("druntime library missing: " ~ druntimeLib);

    string[] flags = ["-conf=", "-I" ~ importDir, "-I" ~ phobosDir, "-w", "-de", "-g",
        "-preview=dip1000", "-preview=dtorfields", "-preview=fieldwise", modelFlag]
        ~ builtDmdOptFlags();
    if (osName != "windows")
        flags ~= "-fPIC";

    string signature = pathSignature(
        ["phobos", model, optimize ? "opt" : "debug"],
        [buildNormalizedPath(phobosDir, "std"), buildNormalizedPath(phobosDir, "etc")],
        [druntimeLib, builtDmd]);
    string phobosStamp = "phobos-" ~ model;
    string phobosUnittestStamp = "phobos-unittest-" ~ model;
    bool needLib = !upToDate(phobosStamp, signature, [phobosLib]);
    bool needUnittest = !upToDate(phobosUnittestStamp, signature ~ "|unittest",
        [phobosUnittest]);
    if (!needLib)
        writeln("up to date: phobos (" ~ model ~ ")");
    if (!needUnittest)
        writeln("up to date: phobos-unittest (" ~ model ~ ")");
    if (!needLib && !needUnittest)
        return;

    if (needLib) {
        clearStamp(phobosStamp);
        if (exists(phobosLib))
            remove(phobosLib);
    }
    if (needUnittest) {
        clearStamp(phobosUnittestStamp);
        if (exists(phobosUnittest))
            remove(phobosUnittest);
    }

    string zlibObj = buildNormalizedPath(phobosObjDir, "zlib" ~ (osName == "windows" ? ".obj" : ".o"));
    string[] zlibFiles = zlibSources(phobosDir);
    string[] zlibObjs = [zlibObj];

    if (osName == "freebsd") {
        // ImportC cannot parse FreeBSD 14 headers here; compile with the C compiler.
        string zlibAbs = buildNormalizedPath(phobosDir, "etc", "c", "zlib");
        zlibObjs = null;
        foreach (f; zlibFiles) {
            string obj = buildNormalizedPath(phobosObjDir, f[0 .. $ - 2] ~ ".o");
            string[] cflags = [cc, "-c", modelFlag, "-fPIC", "-std=c11"];
            if (optimize)
                cflags ~= "-O3";
            runOrDie(cflags ~ ["-I" ~ zlibAbs,
                buildNormalizedPath(zlibAbs, f), "-o", obj], phobosDir);
            zlibObjs ~= obj;
        }
    } else {
        string[] zflags = ["-c", "-of=" ~ zlibObj] ~ flags;
        if (osName != "windows")
            zflags ~= "-P=-DHAVE_UNISTD_H";
        zflags ~= "-P=-Ietc/c/zlib";
        zflags ~= zlibFiles.map!(f => "etc/c/zlib/" ~ f).array;
        runOrDie([builtDmd] ~ zflags, phobosDir);
    }

    string[] sources = phobosSources(phobosDir);
    string[] libCmd = [builtDmd, "-lib", "-of=" ~ phobosLib, "-od=" ~ phobosObjDir]
        ~ flags ~ [druntimeLib] ~ sources ~ zlibObjs;
    string[] compileFlags = flags.filter!(f => f != "-inline").array
        ~ ["-unittest", "-version=StdUnittest"];
    string objExt = osName == "windows" ? ".obj" : ".o";
    string unittestObjRoot = buildNormalizedPath(objDir, "phobos-unittest");
    string[] unittestObjs;
    string[][] moduleCmds;
    if (needUnittest) {
        if (exists(unittestObjRoot))
            rmdirRecurse(unittestObjRoot);
        foreach (src; sources) {
            string stem = src[0 .. $ - 2];
            string obj = buildNormalizedPath(unittestObjRoot, stem ~ objExt);
            mkdirRecurse(dirName(obj));
            unittestObjs ~= obj;
            moduleCmds ~= [builtDmd, "-c", "-of=" ~ obj] ~ compileFlags ~ [src];
        }
    }

    string[][] cmds;
    if (needLib)
        cmds ~= libCmd;
    cmds ~= moduleCmds;
    runOrDieParallel(cmds, phobosDir);

    if (needLib) {
        if (!exists(phobosLib))
            die("phobos build did not produce " ~ phobosLib);
        recordStamp(phobosStamp, signature);
    }
    if (needUnittest) {
        string[] linkFlags = compileFlags ~ ["-defaultlib=", "-debuglib="];
        string[] linkCmd = [builtDmd, "-of=" ~ phobosUnittest,
            "-od=" ~ buildNormalizedPath(objDir, "phobos-unittest-link")]
            ~ linkFlags
            ~ [buildNormalizedPath(root, "druntime", "src", "test_runner.d")]
            ~ unittestObjs ~ zlibObjs ~ [druntimeLib]
            ~ (osName == "windows" ? [] :
               (osName == "osx" ? [] : ["-L-lpthread", "-L-lm"]))
            ~ (osName == "linux" ? ["-L-ldl"] : []);
        runOrDie(linkCmd, phobosDir);
        if (!exists(phobosUnittest))
            die("phobos-unittest build did not produce " ~ phobosUnittest);
        recordStamp(phobosUnittestStamp, signature ~ "|unittest");
    }
}

void writeCompilerConfig() {
    string confName = osName == "windows" ? "sc.ini" : "dmd.conf";
    if (osName == "windows") {
        string defaultLib = exists(buildNormalizedPath(root, "phobos", "std"))
            ? "-defaultlib=phobos" : "-defaultlib=druntime";
        string conf = `[Version]
version=7.51 Build 020


; environment for both 32/64 bit
[Environment]
DFLAGS="-I%@P%\..\..\src\phobos" "-I%@P%\..\..\src\druntime\import" ` ~ defaultLib ~ `

[Environment32]
LIB=%@P%\..\lib32

[Environment64]
LIB=%@P%\..\lib64
`;
        writeFile(buildNormalizedPath(binDir, confName), conf);
        return;
    }

    string extras = installerExtrasDir();
    if (extras.length > 0) {
        if (osName == "linux") {
            string extraConf = buildNormalizedPath(extras, "linux", "dmd2", "linux", "bin" ~ model, "dmd.conf");
            if (exists(extraConf)) {
                publishFile(extraConf, buildNormalizedPath(binDir, confName));
                return;
            }
        } else if (osName == "osx") {
            string extraConf = buildNormalizedPath(extras, "osx", "dmd2", "osx", "bin", "dmd.conf");
            string extraConfX = buildNormalizedPath(extras, "osx", "dmd2", "osx", "bin", "dmdx.conf");
            if (exists(extraConf)) {
                publishFile(extraConf, buildNormalizedPath(binDir, confName));
                if (exists(extraConfX))
                    publishFile(extraConfX, buildNormalizedPath(binDir, "dmdx.conf"));
                return;
            }
        }
    }

    string[] templateCandidates = [
        buildNormalizedPath(root, "compiler", "ini", osName, binDirName, confName),
        buildNormalizedPath(root, "compiler", "ini", osName, "bin", confName),
    ];
    foreach (tpl; templateCandidates) {
        if (exists(tpl)) {
            publishFile(tpl, buildNormalizedPath(binDir, confName));
            if (osName == "osx") {
                string extraConfX = buildNormalizedPath(root, "compiler", "ini", "osx", "bin", "dmdx.conf");
                if (exists(extraConfX))
                    publishFile(extraConfX, buildNormalizedPath(binDir, "dmdx.conf"));
            }
            return;
        }
    }

    string exportDynamic = osName == "osx" ? "" : " -L--export-dynamic";
    string pic = osName == "osx" ? "" : " -fPIC";
    string conf = `[Environment32]
DFLAGS=-I%@P%/../../src/phobos -I%@P%/../../src/druntime/import -L-L%@P%/../lib32` ~ exportDynamic ~ pic ~ `

[Environment64]
DFLAGS=-I%@P%/../../src/phobos -I%@P%/../../src/druntime/import -L-L%@P%/../lib64` ~ exportDynamic ~ pic ~ `
`;
    writeFile(buildNormalizedPath(binDir, confName), conf);
}

void publishSdkSources() {
    string versionPath = buildNormalizedPath(root, "VERSION");
    writeFile(buildNormalizedPath(srcDir, "VERSION"), readText(versionPath).strip);

    string compilerSrc = exists(buildNormalizedPath(root, "compiler", "src", "dmd"))
        ? buildNormalizedPath(root, "compiler", "src")
        : buildNormalizedPath(root, "src");
    publishTreeExcept(compilerSrc, buildNormalizedPath(srcDir, "dmd"));

    string druntimeDir = buildNormalizedPath(root, "druntime");
    publishTreeExcept(druntimeDir, buildNormalizedPath(srcDir, "druntime"));

    string phobosDir = buildNormalizedPath(root, "phobos");
    if (exists(buildNormalizedPath(phobosDir, "std")))
        publishTreeExcept(phobosDir, buildNormalizedPath(srcDir, "phobos"));
}

string installerExtrasDir() {
    string extras = buildNormalizedPath(root, "installer", "create_dmd_release", "extras");
    return exists(extras) ? extras : "";
}

void installSdkExtras() {
    mkdirRecurse(buildNormalizedPath(gen, "html"));

    string extras = installerExtrasDir();
    if (extras.length > 0) {
        string allDir = buildNormalizedPath(extras, "all", "dmd2");
        if (exists(allDir)) {
            foreach (entry; dirEntries(allDir, SpanMode.shallow, false)) {
                string name = baseName(entry.name);
                string destination = buildNormalizedPath(gen, name);
                if (entry.isDir)
                    copyTree(entry.name, destination);
                else
                    publishFile(entry.name, destination);
            }
        }
    }

    string logo = buildNormalizedPath(gen, "html", "dmlogo.gif");
    if (!exists(logo)) {
        string fallbackLogo = buildNormalizedPath(root, "dlang.org", "images", "dmlogo.gif");
        if (exists(fallbackLogo))
            publishFile(fallbackLogo, logo);
    }

    string licensePath = buildNormalizedPath(root, "LICENSE.txt");
    if (!exists(buildNormalizedPath(gen, "license.txt")) && exists(licensePath))
        publishFile(licensePath, buildNormalizedPath(gen, "license.txt"));

    if (!exists(buildNormalizedPath(gen, "README.TXT")))
        writeFile(buildNormalizedPath(gen, "README.TXT"),
            "\n\tDigital Mars D Compiler Package\n\t-------------------------------\n");
}

void installBinExtras() {
    string extras = installerExtrasDir();
    string readmeSrc;
    if (osName == "windows") {
        string sub = model == "64" ? "bin64" : "bin";
        if (extras.length > 0)
            readmeSrc = buildNormalizedPath(extras, "windows", "dmd2", "windows", sub, "README.TXT");
        string destination = buildNormalizedPath(binDir, "README.TXT");
        if (readmeSrc.length > 0 && exists(readmeSrc))
            publishFile(readmeSrc, destination);
        else if (!exists(destination)) {
            string header = model == "64" ? "Win64 files" : "Win32 files";
            writeFile(destination, "\n" ~ header ~ "\n-----------\n\n" ~
                "dmd.exe\t\tD compiler\t\t\thttp://dlang.org/dmd-windows.html\n" ~
                "sc.ini\t\tD compiler configuration file\thttp://dlang.org/dmd-windows.html#sc_ini\n" ~
                "ddemangle.exe\tD symbol demangler\n" ~
                "dub.exe\t\tD's package manager\t\thttps://github.com/dlang/dub\n" ~
                "dustmite.exe\tD source code minimizer\thttps://github.com/CyberShadow/DustMite\n" ~
                "libcurl.dll\tCurl Library\t\t\thttps://curl.se/\n" ~
                "lld-link.exe\tLLVM Linker\t\t\thttps://lld.llvm.org/\n" ~
                "rdmd.exe\tRun D program as a script\thttp://dlang.org/rdmd.html\n");
        }

    } else if (osName == "linux") {
        string sub = "bin" ~ model;
        if (extras.length > 0)
            readmeSrc = buildNormalizedPath(extras, "linux", "dmd2", "linux", sub, "README.TXT");
        string destination = buildNormalizedPath(binDir, "README.TXT");
        if (readmeSrc.length > 0 && exists(readmeSrc))
            publishFile(readmeSrc, destination);
        else if (!exists(destination))
            writeFile(destination, "\nLinux files\n-----------\n\n" ~
                "dmd\t\tD compiler\t\t\thttp://dlang.org/dmd-linux.html\n" ~
                "dmd.conf\tD compiler configuration file\thttp://dlang.org/dmd-linux.html#dmd_conf\n" ~
                "rdmd\t\tRun D program as a script\thttp://dlang.org/rdmd.html\n");
    }
}

string moduleDocName(string relPath) {
    string p = relPath.replace("\\", "/");
    if (p.endsWith(".dd"))
        p = p[0 .. $ - 3];
    else if (p.endsWith(".d"))
        p = p[0 .. $ - 2];
    if (p.endsWith("/package"))
        p = p[0 .. $ - 8];
    return p.replace("/", "_") ~ ".html";
}

void copyDirContents(string source, string destination, string[] skipTop = []) {
    if (!exists(source))
        return;
    mkdirRecurse(destination);
    foreach (entry; dirEntries(source, SpanMode.shallow, false)) {
        string name = baseName(entry.name);
        if (skipTop.canFind(name))
            continue;
        string target = buildNormalizedPath(destination, name);
        if (entry.isDir)
            copyDirContents(entry.name, target);
        else
            copy(entry.name, target);
    }
}

struct DocJob {
    string docsDmd;
    string sourceRel;
    string output;
    string[] macroFiles;
    string[] flags;
    bool allowFailure;
}

DocJob[] docJobs;

void ddocPage(string docsDmd, string sourceRel, string output, string[] macroFiles,
              string[] flags, bool allowFailure = false) {
    docJobs ~= DocJob(docsDmd, sourceRel, output, macroFiles, flags, allowFailure);
}

__gshared string ddocPreprocessor;

string buildDdocPreprocessor(string buildCompiler, string docsDmd, string dlangDir) {
    // Build the existing dlang.org/ddoc dub project unchanged. Its dub.sdl
    // expects the dmd repository at ../../dmd relative to the dlang.org
    // checkout, so mirror that layout in scratch.
    string envDir = buildNormalizedPath(scratch, "ddoc_env");
    if (exists(envDir))
        rmdirRecurse(envDir);
    string ddocDir = buildNormalizedPath(envDir, "dlang.org", "ddoc");
    copyTree(buildNormalizedPath(dlangDir, "ddoc"), ddocDir);
    publishFile(buildNormalizedPath(root, "compiler", "src", "dmd", "cli.d"),
        buildNormalizedPath(envDir, "dmd", "compiler", "src", "dmd", "cli.d"));

    string dub = buildNormalizedPath(dirName(docsDmd), "dub" ~ exeSuffix());
    if (!exists(dub))
        dub = findOnPath("dub");
    if (dub.length == 0 || !exists(dub))
        die("dub is required to build the ddoc preprocessor");
    runOrDie([dub, "build", "--compiler=" ~ buildCompiler, "--root=" ~ ddocDir], root);
    string exe = buildNormalizedPath(ddocDir, "ddoc_preprocessor" ~ exeSuffix());
    if (!exists(exe))
        die("ddoc preprocessor build produced no executable");
    return exe;
}

void executeDocJob(DocJob job) {
    string[] cmd = [ddocPreprocessor,
        "--compiler=" ~ job.docsDmd,
        "--spec-dir=" ~ buildNormalizedPath(root, "spec"),
        "-Df=" ~ job.output]
        ~ job.flags ~ job.macroFiles ~ [job.sourceRel];
    int status;
    try {
        Pid pid;
        synchronized (spawnMutex) {
            pid = spawnProcess(cmd, std.stdio.stdin, std.stdio.stdout, std.stdio.stderr,
                null, Config.none, root);
        }
        status = wait(pid);
    } catch (Exception e) {
        if (job.allowFailure) {
            writeln("warning: ddoc failed for " ~ job.sourceRel ~ ": " ~ e.msg);
            return;
        }
        die("ddoc failed for " ~ job.sourceRel ~ ": " ~ e.msg);
    }
    if (status != 0) {
        if (job.allowFailure) {
            writeln("warning: ddoc failed for " ~ job.sourceRel ~ " (status " ~ to!string(status) ~ ")");
            return;
        }
        die("ddoc failed for " ~ job.sourceRel ~ " (status " ~ to!string(status) ~ ")");
    }
}

void runDocJobs() {
    foreach (job; docJobs) {
        string dir = dirName(job.output);
        if (!exists(dir))
            mkdirRecurse(dir);
    }
    // Longest jobs first so the tail never leaves most workers waiting on one
    // final large module.
    docJobs.sort!((a, b) {
        string pa = buildNormalizedPath(root, a.sourceRel);
        string pb = buildNormalizedPath(root, b.sourceRel);
        auto sa = exists(pa) ? getSize(pa) : 0;
        auto sb = exists(pb) ? getSize(pb) : 0;
        return sa > sb;
    });
    uint cores = cast(uint) totalCPUs;
    defaultPoolThreads = cores > 1 ? cores - 1 : 1;
    foreach (job; parallel(docJobs, 1))
        executeDocJob(job);
}

string druntimeDocOS(string rel) {
    if (rel.startsWith("core/sys/linux/") || rel.startsWith("core/sys/posix/") ||
        rel.startsWith("core/sys/bionic/"))
        return "linux";
    if (rel.startsWith("core/sys/darwin/"))
        return "osx";
    if (rel.startsWith("core/sys/freebsd/"))
        return "freebsd";
    if (rel.startsWith("core/sys/openbsd/"))
        return "openbsd";
    if (rel.startsWith("core/sys/solaris/"))
        return "solaris";
    if (rel.startsWith("core/sys/dragonflybsd/"))
        return "dragonflybsd";
    return "";
}

void buildDocs() {
    string dlangDir = buildNormalizedPath(root, "dlang.org");
    string specDir = buildNormalizedPath(root, "spec");
    if (!exists(dlangDir) || !exists(specDir)) {
        writeln("warning: dlang.org or spec sources not found; skipping docs");
        return;
    }

    docJobs = null;
    string docsModel = targetModels[0];
    string docsDmd = buildNormalizedPath(gen, osDir, "bin" ~ docsModel, "dmd" ~ exeSuffix());
    string docsRoot = buildNormalizedPath(gen, "html", "d");
    string docsGen = buildNormalizedPath(scratch, "docs");

    string phobosDir = buildNormalizedPath(root, "phobos");
    bool havePhobos = exists(buildNormalizedPath(phobosDir, "std"));
    string[] docDirs = [
        dlangDir,
        specDir,
        buildNormalizedPath(root, "druntime", "src"),
        buildNormalizedPath(root, "compiler", "src"),
    ];
    if (havePhobos)
        docDirs ~= phobosDir;
    string docsSignature = pathSignature(
        ["docs", docsModel, optimize ? "opt" : "debug"],
        docDirs,
        [docsDmd, buildNormalizedPath(root, "VERSION")]);
    if (!docsOnlyMode && upToDate("docs", docsSignature, [docsRoot])) {
        writeln("up to date: docs");
        return;
    }

    clearStamp("docs");
    if (exists(docsRoot))
        rmdirRecurse(docsRoot);
    mkdirRecurse(docsRoot);
    mkdirRecurse(docsGen);
    string docsResources = buildNormalizedPath(scratch, "obj", docsModel, "dmd_resources");
    writeFile(buildNormalizedPath(docsResources, "VERSION"),
        readText(buildNormalizedPath(root, "VERSION")).strip);
    writeFile(buildNormalizedPath(docsResources, "SYSCONFDIR.imp"), "/etc");
    ddocPreprocessor = buildDdocPreprocessor(hostDmd, docsDmd, dlangDir);

    string latest = exists(buildNormalizedPath(dlangDir, "VERSION"))
        ? readText(buildNormalizedPath(dlangDir, "VERSION")).strip
        : readText(buildNormalizedPath(root, "VERSION")).strip;
    string latestDdoc = buildNormalizedPath(docsGen, latest ~ ".ddoc");
    writeFile(latestDdoc, "LATEST=" ~ latest);

    // Generate the module menu using the dlang.org modlist helper.
    string modlistExe = buildNormalizedPath(docsGen, "modlist" ~ exeSuffix());
    string modlistObj = buildNormalizedPath(docsGen, "modlist_obj");
    runOrDie([docsDmd, "-of=" ~ modlistExe, "-od=" ~ modlistObj,
        buildNormalizedPath(dlangDir, "tools", "modlist.d")], root);

    string[] excludes = [
        "core.internal", "core.stdc.config", "core.sys",
        "std.algorithm.internal", "std.c", "std.internal", "std.regex.internal",
        "std.digest.digest", "std.windows.registry", "std.typetuple",
        "etc.c.odbc.odbc32", "etc.c.odbc.odbc64", "msvc_dmc", "msvc_lib",
        "dmd.libmach", "dmd.libmscoff", "dmd.scanmach", "dmd.scanmscoff",
    ];
    string[] dumps = ["object", "std", "etc", "core", "core.sys",
        "dmd", "rt", "core.internal.array", "core.internal.util"];
    string[] modlistArgs = [modlistExe,
        buildNormalizedPath(root, "druntime", "src"),
        buildNormalizedPath(root, "compiler", "src")];
    if (havePhobos)
        modlistArgs ~= phobosDir;
    foreach (e; excludes)
        modlistArgs ~= "--ex=" ~ e;
    foreach (i; ["dmd", "rt", "core.internal"])
        modlistArgs ~= "--internal=" ~ i;
    foreach (d; dumps)
        modlistArgs ~= ["--dump", d];
    auto modlistResult = execute(modlistArgs, null, Config.none, size_t.max, root);
    if (modlistResult.status != 0) {
        if (modlistResult.output.length > 0)
            writeln(modlistResult.output.strip());
        die("modlist generation failed");
    }
    string modlistDdoc = buildNormalizedPath(docsGen, "modlist-release.ddoc");
    writeFile(modlistDdoc, modlistResult.output);

    string macroMacros = buildNormalizedPath(dlangDir, "macros.ddoc");
    string macroHtml = buildNormalizedPath(dlangDir, "html.ddoc");
    string macroDlang = buildNormalizedPath(dlangDir, "dlang.org.ddoc");
    string macroKeywords = buildNormalizedPath(dlangDir, "keywords.ddoc");
    string macroDoc = buildNormalizedPath(dlangDir, "doc.ddoc");
    string macroStd = buildNormalizedPath(dlangDir, "std.ddoc");
    string macroStdNav = buildNormalizedPath(dlangDir, "std_navbar-release.ddoc");

    string[] siteDdoc = [macroMacros, macroHtml, macroDlang, macroKeywords, macroDoc, latestDdoc];
    string[] stdDdoc = [macroMacros, macroHtml, macroKeywords, macroDlang,
        latestDdoc, macroStd, macroStdNav, modlistDdoc];

    // Language spec
    foreach (rel; collectFiles(specDir, ".dd")) {
        string name = baseName(rel);
        ddocPage(docsDmd, "spec/" ~ rel,
            buildNormalizedPath(docsRoot, "spec", name[0 .. $ - 3] ~ ".html"),
            siteDdoc ~ [buildNormalizedPath(specDir, "spec.ddoc")], [], true);
    }

    // Website pages
    string[] rootPages = [
        "acknowledgements", "areas-of-d-usage", "ascii-table", "bugstats",
        "community", "comparison", "contributing", "deprecate", "dmd",
        "documentation", "download", "dstyle", "forum-template", "gpg_keys",
        "howto-promote", "htod", "index", "install", "menu", "oci",
        "orgs-using-d", "overview", "rdmd", "resources", "search", "security",
        "tuple", "wc", "windbg",
    ];
    foreach (name; rootPages) {
        string source = "dlang.org/" ~ name ~ ".dd";
        if (exists(buildNormalizedPath(dlangDir, name ~ ".dd")))
            ddocPage(docsDmd, source, buildNormalizedPath(docsRoot, name ~ ".html"),
                siteDdoc, [], true);
    }
    ddocPage(docsDmd, "dlang.org/404.dd", buildNormalizedPath(docsRoot, "404.html"),
        siteDdoc ~ [buildNormalizedPath(dlangDir, "errorpage.ddoc")], [], true);

    foreach (rel; collectFiles(buildNormalizedPath(dlangDir, "articles"), ".dd")) {
        string name = baseName(rel);
        ddocPage(docsDmd, "dlang.org/articles/" ~ rel,
            buildNormalizedPath(docsRoot, "articles", name[0 .. $ - 3] ~ ".html"),
            siteDdoc ~ [buildNormalizedPath(dlangDir, "articles", "articles.ddoc")], [], true);
    }
    foreach (rel; collectFiles(buildNormalizedPath(dlangDir, "foundation"), ".dd")) {
        string name = baseName(rel);
        if (name == "contributors.dd")
            continue;
        ddocPage(docsDmd, "dlang.org/foundation/" ~ rel,
            buildNormalizedPath(docsRoot, "foundation", name[0 .. $ - 3] ~ ".html"),
            siteDdoc ~ [buildNormalizedPath(dlangDir, "foundation", "foundation.ddoc")], [], true);
    }
    foreach (rel; collectFiles(buildNormalizedPath(dlangDir, "gsoc"), ".dd")) {
        string name = baseName(rel);
        ddocPage(docsDmd, "dlang.org/gsoc/" ~ rel,
            buildNormalizedPath(docsRoot, "gsoc", name[0 .. $ - 3] ~ ".html"),
            siteDdoc, [], true);
    }
    foreach (rel; collectFiles(buildNormalizedPath(dlangDir, "changelog"), ".dd")) {
        string name = baseName(rel);
        string[] macros = siteDdoc ~ [buildNormalizedPath(dlangDir, "changelog", "changelog.ddoc")];
        if (name.endsWith("_pre.dd"))
            macros ~= buildNormalizedPath(dlangDir, "changelog", "prerelease.ddoc");
        if (name == "pending.dd")
            macros ~= buildNormalizedPath(dlangDir, "changelog", "pending.ddoc");
        ddocPage(docsDmd, "dlang.org/changelog/" ~ rel,
            buildNormalizedPath(docsRoot, "changelog", name[0 .. $ - 3] ~ ".html"),
            macros, [], true);
    }
    foreach (os; ["windows", "linux", "osx", "freebsd"]) {
        ddocPage(docsDmd, "dlang.org/dcompiler.dd",
            buildNormalizedPath(docsRoot, "dmd-" ~ os ~ ".html"),
            siteDdoc ~ [buildNormalizedPath(dlangDir, os ~ ".ddoc")], [], true);
    }

    // Static website assets
    copyDirContents(buildNormalizedPath(dlangDir, "css"), buildNormalizedPath(docsRoot, "css"));
    copyDirContents(buildNormalizedPath(dlangDir, "js"), buildNormalizedPath(docsRoot, "js"));
    copyDirContents(buildNormalizedPath(dlangDir, "images"), buildNormalizedPath(docsRoot, "images"), ["original"]);
    foreach (name; ["fetch-issue-cnt.php", "robots.txt", ".htaccess", ".dpl_rewrite_map.txt",
                    "ads.txt", "d-keyring.gpg", "d-keyring.gpg.sig", "d-security.asc",
                    "favicon.ico"]) {
        string source = buildNormalizedPath(dlangDir, name);
        if (exists(source))
            publishFile(source, buildNormalizedPath(docsRoot, name));
    }
    if (havePhobos) {
        string zlibDocs = buildNormalizedPath(docsRoot, "zlib");
        mkdirRecurse(zlibDocs);
        foreach (name; ["ChangeLog", "README", "zlib.3"]) {
            string source = buildNormalizedPath(phobosDir, "etc", "c", "zlib", name);
            if (exists(source))
                publishFile(source, buildNormalizedPath(zlibDocs, name));
        }
    }

    // druntime API docs
    string druntimeSrc = buildNormalizedPath(root, "druntime", "src");
    string[] druntimeMacros = [buildNormalizedPath(root, "druntime", "project.ddoc")] ~ stdDdoc;
    foreach (rel; collectFiles(druntimeSrc, ".d")) {
        if (baseName(rel) == "test_runner.d")
            continue;
        string[] flags = ["-version=CoreDdoc"];
        string targetOS = druntimeDocOS(rel);
        if (targetOS.length == 0)
            targetOS = "linux";
        flags ~= "-os=" ~ targetOS;
        ddocPage(docsDmd, "druntime/src/" ~ rel,
            buildNormalizedPath(docsRoot, "phobos", moduleDocName(rel)), druntimeMacros, flags, true);
    }

    // phobos API docs
    if (havePhobos) {
        string[] phobosMacros = [buildNormalizedPath(phobosDir, "project.ddoc")] ~ stdDdoc;
        string[] phobosFlags = ["-m" ~ docsModel, "-version=StdDdoc", "-os=linux"];
        if (exists(buildNormalizedPath(phobosDir, "index.dd")))
            ddocPage(docsDmd, "phobos/index.dd",
                buildNormalizedPath(docsRoot, "phobos", "index.html"),
                phobosMacros, phobosFlags, true);
        string[] phobosMods;
        foreach (sub; ["std", "etc"]) {
            string dir = buildNormalizedPath(phobosDir, sub);
            if (exists(dir))
                foreach (rel; collectFiles(dir, ".d"))
                    phobosMods ~= sub ~ "/" ~ rel;
        }
        phobosMods.sort();
        foreach (rel; phobosMods)
            ddocPage(docsDmd, "phobos/" ~ rel,
                buildNormalizedPath(docsRoot, "phobos", moduleDocName(rel)),
                phobosMacros, phobosFlags, true);
    }

    // dmd compiler API docs
    string compilerSrc = buildNormalizedPath(root, "compiler", "src");
    string dmdSrc = buildNormalizedPath(compilerSrc, "dmd");
    string[] dmdMacros = [buildNormalizedPath(compilerSrc, "project.ddoc")] ~ stdDdoc;
    string[] dmdFlags = ["-m" ~ docsModel, "-os=linux",
        "-I" ~ compilerSrc, "-I" ~ dmdSrc,
        "-J" ~ buildNormalizedPath(scratch, "obj", docsModel, "dmd_resources"),
        "-J" ~ buildNormalizedPath(dmdSrc, "res"), "-Dd" ~ dlangDir];
    foreach (rel; collectFiles(dmdSrc, ".d")) {
        ddocPage(docsDmd, "compiler/src/dmd/" ~ rel,
            buildNormalizedPath(docsRoot, "phobos", "dmd_" ~ moduleDocName(rel)),
            dmdMacros, dmdFlags, true);
    }

    runDocJobs();
    recordStamp("docs", docsSignature);
}

void removeBuildDebris(string dir) {
    if (!exists(dir))
        return;
    foreach (entry; dirEntries(dir, SpanMode.depth, false)) {
        if (entry.isDir)
            continue;
        if (entry.name.endsWith(".ilk"))
            remove(entry.name);
    }
}

void tidy() {
    foreach (m; targetModels) {
        string bd = osName == "osx" ? "bin" : "bin" ~ m;
        removeBuildDebris(buildNormalizedPath(gen, osDir, bd));
    }
    if (exists(scratch))
        rmdirRecurse(scratch);
}

void buildDtools() {
    string dtoolsDir = buildNormalizedPath(root, "dtools");
    if (!exists(dtoolsDir)) {
        writeln("skipping tools (dtools not found at " ~ dtoolsDir ~ ")");
        return;
    }

    string druntimeLib = buildNormalizedPath(libDir, osName == "windows" ? "druntime.lib" : "libdruntime.a");
    string phobosLib = buildNormalizedPath(libDir, osName == "windows" ? "phobos.lib" : "libphobos2.a");
    if (!exists(phobosLib) || !exists(buildNormalizedPath(root, "phobos", "std"))) {
        writeln("skipping tools (phobos not built)");
        return;
    }

    string[] tools = [
        "catdoc.d", "checkwhitespace.d", "contributors.d", "ddemangle.d",
        "detab.d", "rdmd.d", "tolf.d", "updatecopyright.d",
        "changed.d", "dget.d",
    ];

    string[] flags = ["-g", "-w", "-de", "-preview=dip1000", modelFlag] ~ builtDmdOptFlags();
    if (osName != "windows")
        flags ~= "-fPIC";

    string[] commonFiles = [builtDmd, druntimeLib, phobosLib];
    struct PendingTool {
        string stampName;
        string signature;
        string outPath;
        string[] cmd;
    }
    PendingTool[] pending;

    void queueTool(string stampName, string signature, string outPath, string[] cmd) {
        if (upToDate(stampName, signature, [outPath])) {
            writeln("up to date: " ~ baseName(outPath) ~ " (" ~ model ~ ")");
            return;
        }
        clearStamp(stampName);
        if (exists(outPath))
            remove(outPath);
        pending ~= PendingTool(stampName, signature, outPath, cmd);
    }

    foreach (tool; tools) {
        string source = buildNormalizedPath(dtoolsDir, tool);
        if (!exists(source))
            continue;
        string name = baseName(tool)[0 .. $ - 2];
        string outPath = buildNormalizedPath(toolsDir, name ~ exeSuffix());
        string signature = pathSignature(["tool", name, model, optimize ? "opt" : "debug"],
            [], [source] ~ commonFiles);
        string stampName = "tool-" ~ model ~ "-" ~ name;
        queueTool(stampName, signature, outPath,
            [builtDmd, "-of=" ~ outPath,
             "-od=" ~ buildNormalizedPath(objDir, "dtools", name)] ~ flags ~ [tool]);
    }

    string[] dustmite = [
        "DustMite/dustmite.d", "DustMite/splitter.d", "DustMite/polyhash.d",
    ];
    if (exists(buildNormalizedPath(dtoolsDir, dustmite[0]))) {
        string outPath = buildNormalizedPath(toolsDir, "dustmite" ~ exeSuffix());
        string[] dustFiles;
        foreach (f; dustmite)
            dustFiles ~= buildNormalizedPath(dtoolsDir, f);
        string signature = pathSignature(["tool", "dustmite", model, optimize ? "opt" : "debug"],
            [], dustFiles ~ commonFiles);
        string stampName = "tool-" ~ model ~ "-dustmite";
        queueTool(stampName, signature, outPath,
            [builtDmd, "-of=" ~ outPath,
             "-od=" ~ buildNormalizedPath(objDir, "dtools", "dustmite"),
             "-version=Dlang_Tools"] ~ flags ~ dustmite);
    }

    // dman needs d-tags.json, which is normally produced by the docs build.
    if (exists(buildNormalizedPath(dtoolsDir, "d-tags.json"))) {
        string outPath = buildNormalizedPath(toolsDir, "dman" ~ exeSuffix());
        string signature = pathSignature(["tool", "dman", model, optimize ? "opt" : "debug"],
            [], [buildNormalizedPath(dtoolsDir, "dman.d"),
                 buildNormalizedPath(dtoolsDir, "d-tags.json")] ~ commonFiles);
        string stampName = "tool-" ~ model ~ "-dman";
        queueTool(stampName, signature, outPath,
            [builtDmd, "-of=" ~ outPath,
             "-od=" ~ buildNormalizedPath(objDir, "dtools", "dman"),
             "-J" ~ dtoolsDir] ~ flags ~ ["dman.d"]);
    }

    if (pending.length > 0) {
        string[][] cmds;
        foreach (p; pending)
            cmds ~= p.cmd;
        runOrDieParallel(cmds, dtoolsDir);
        foreach (p; pending) {
            if (!exists(p.outPath))
                die("tool build did not produce " ~ p.outPath);
            recordStamp(p.stampName, p.signature);
        }
    }
}

void buildDub() {
    string dubDir = buildNormalizedPath(root, "dub");
    if (!exists(buildNormalizedPath(dubDir, "build.d")) ||
        !exists(buildNormalizedPath(dubDir, "build-files.txt"))) {
        writeln("skipping dub (not found at " ~ dubDir ~ ")");
        return;
    }

    string outPath = buildNormalizedPath(toolsDir, "dub" ~ exeSuffix());
    string druntimeLib = buildNormalizedPath(libDir, osName == "windows" ? "druntime.lib" : "libdruntime.a");
    string phobosLib = buildNormalizedPath(libDir, osName == "windows" ? "phobos.lib" : "libphobos2.a");
    string signature = pathSignature(
        ["dub", model, optimize ? "opt" : "debug"],
        [buildNormalizedPath(dubDir, "source")],
        [buildNormalizedPath(dubDir, "build.d"),
         buildNormalizedPath(dubDir, "build-files.txt"),
         builtDmd, druntimeLib, phobosLib]);
    string stampName = "dub-" ~ model;
    if (upToDate(stampName, signature, [outPath])) {
        writeln("up to date: dub (" ~ model ~ ")");
        return;
    }

    clearStamp(stampName);
    if (exists(outPath))
        remove(outPath);
    string versionFile = buildNormalizedPath(dubDir, "source", "dub", "version_.d");
    if (!exists(versionFile))
        die("dub version file missing: " ~ versionFile);
    string[] flags = ["-w", modelFlag] ~ builtDmdOptFlags();
    runOrDie([builtDmd, "-of=" ~ outPath,
        "-od=" ~ buildNormalizedPath(objDir, "dub"),
        "-I" ~ buildNormalizedPath(dubDir, "source"),
        "-version=DubUseCurl", "-version=DubApplication"]
        ~ flags ~ ["@build-files.txt"], dubDir);
    if (!exists(outPath))
        die("dub build did not produce " ~ buildNormalizedPath(outPath));
    recordStamp(stampName, signature);
}

void configureModel(string m) {
    model = m;
    modelFlag = "-m" ~ model;
    if (osName == "osx") {
        binDirName = "bin";
        libDirName = "lib";
    } else {
        binDirName = "bin" ~ model;
        libDirName = "lib" ~ model;
    }
    binDir = buildNormalizedPath(gen, osDir, binDirName);
    libDir = buildNormalizedPath(gen, osDir, libDirName);
    toolsDir = binDir;
    builtDmd = buildNormalizedPath(binDir, "dmd" ~ exeSuffix());
    objDir = buildNormalizedPath(scratch, "obj", model);

    mkdirRecurse(binDir);
    mkdirRecurse(libDir);
    installBinExtras();
    mkdirRecurse(objDir);
    mkdirRecurse(buildNormalizedPath(objDir, "dmd"));
    mkdirRecurse(buildNormalizedPath(objDir, "druntime"));
    mkdirRecurse(buildNormalizedPath(objDir, "phobos"));
    mkdirRecurse(buildNormalizedPath(objDir, "dtools"));
}

void runModelStages() {
    step("[3/9] build dmd (" ~ osName ~ "/" ~ model ~ ")");
    buildDmd();

    step("[4/9] build druntime (" ~ osName ~ "/" ~ model ~ ")");
    buildDruntime();

    step("[5/9] build phobos (" ~ osName ~ "/" ~ model ~ ")");
    buildPhobos();

    step("[6/9] configure compiler (" ~ osName ~ "/" ~ model ~ ")");
    writeCompilerConfig();

    step("[7/9] build (d)tools (" ~ osName ~ "/" ~ model ~ ")");
    buildDtools();

    step("[8/9] build dub (" ~ osName ~ "/" ~ model ~ ")");
    buildDub();

    step("[9/9] validate (" ~ osName ~ "/" ~ model ~ ")");
    validateSdk();

    removeBuildDebris(binDir);
}

void runModelsParallel() {
    prefetchToolchainAssets();
    Pid[] pids;
    string[] logs;
    foreach (m; targetModels) {
        string logPath = buildNormalizedPath(scratch, "model-" ~ m ~ ".log");
        logs ~= logPath;
        auto logFile = File(logPath, "wb");
        string[] cmd = [selfExe, "--root=" ~ root, "--dcompiler=" ~ hostDmd,
            "--cc=" ~ cc, "--worker-model=" ~ m];
        if (optimize)
            cmd ~= "-O";
        Pid pid;
        synchronized (spawnMutex) {
            pid = spawnProcess(cmd, std.stdio.stdin, logFile, logFile, null,
                Config.none, root);
        }
        logFile.close();
        pids ~= pid;
    }
    int failed;
    foreach (i, pid; pids) {
        int rc;
        try {
            rc = wait(pid);
        } catch (Exception e) {
            rc = -1;
        }
        if (exists(logs[i])) {
            stdout.write(readText(logs[i]));
            stdout.flush();
        }
        if (rc != 0)
            failed = rc != 0 ? rc : -1;
    }
    if (failed != 0)
        die("one or more model builds failed");
}

void validateSdk() {
    string confPath = buildNormalizedPath(binDir, osName == "windows" ? "sc.ini" : "dmd.conf");
    string marker = "dmd sdk ok " ~ model;
    string sample = buildNormalizedPath(objDir, "sdk_smoke.d");
    string exe = buildNormalizedPath(objDir, "sdk_smoke" ~ exeSuffix());
    bool havePhobos = exists(buildNormalizedPath(root, "phobos", "std"));
    if (havePhobos) {
        writeFile(sample,
            "import std.stdio : writeln;\n" ~
            "import core.thread : Thread;\n" ~
            "void main() {\n" ~
            "    assert(Thread.getThis() !is null);\n" ~
            "    writeln(\"" ~ marker ~ "\");\n" ~
            "}\n");
    } else {
        writeFile(sample,
            "import core.thread : Thread;\n" ~
            "import core.stdc.stdio : printf;\n" ~
            "void main() {\n" ~
            "    assert(Thread.getThis() !is null);\n" ~
            "    printf(\"" ~ marker ~ "\\n\");\n" ~
            "}\n");
    }
    if (exists(exe))
        remove(exe);
    string[] compileCmd = [builtDmd, "-conf=" ~ confPath, "-m" ~ model, "-of=" ~ exe,
        "-od=" ~ buildNormalizedPath(objDir, "sdk_smoke")];
    if (!havePhobos)
        compileCmd ~= "-defaultlib=druntime";
    compileCmd ~= sample;
    runOrDie(compileCmd, objDir);

    string output;
    int rc = runCaptureBounded([exe], output, objDir, dur!"seconds"(60));
    if (rc != 0) {
        if (output.length > 0)
            writeln(output.strip());
        die(rc == Timeout ? "validation sample timed out" : "validation sample failed (exit " ~ to!string(rc) ~ ")");
    }
    string normalized = output.strip.replace("\r", "");
    if (normalized.length == 0 || !normalized.split("\n").any!(l => l.strip == marker))
        die("validation sample produced unexpected output: " ~ output.strip());
}


// ---------------------------------------------------------------------------
// CLI.

string findRepoRoot(string exePath) {
    string dir = dirName(absolutePath(exePath));
    foreach (i; 0 .. 8) {
        if (exists(buildNormalizedPath(dir, "compiler", "src", "build.d")) ||
            exists(buildNormalizedPath(dir, "src", "build.d")) ||
            (exists(buildNormalizedPath(dir, "VERSION")) && exists(buildNormalizedPath(dir, "druntime"))))
            return dir;
        string parent = dirName(dir);
        if (parent == dir)
            break;
        dir = parent;
    }
    return "";
}

void usage() {
    writeln("usage: build-sdk [options]");
    writeln("  --dcompiler=PATH   host D compiler (default: dmd)");
    writeln("  --cc=PATH          C compiler for POSIX runtime assembly/C (default: $CC or cc)");
    writeln("  --root=DIR         repository root (default: derived from executable)");
    writeln("  -O                 build everything optimized, defaults to ldc with -O3 and LTO");
    writeln("  --force            re-copy toolchain assets and rebuild everything");
    writeln("  --docs-only        regenerate html/spec docs using an existing SDK");
    writeln("  --help             show this help");
}

bool canHostBuildModel(string m) {
    if (osName != "windows")
        return m == detectModel();
    if (m == detectModel())
        return true;
    string hostBin = dirName(hostDmd);
    string distRoot = dirName(hostBin);
    string[] libCandidates = m == "64"
        ? [buildNormalizedPath(distRoot, "lib64"), buildNormalizedPath(distRoot, "lib")]
        : [buildNormalizedPath(distRoot, "lib32mscoff"), buildNormalizedPath(distRoot, "lib32"),
           buildNormalizedPath(distRoot, "lib")];
    string runtimeName = m == "64" ? "phobos64.lib" : "phobos32mscoff.lib";
    bool hasMingw;
    bool hasRuntime;
    foreach (c; libCandidates) {
        if (exists(buildNormalizedPath(c, "mingw", "kernel32.lib")))
            hasMingw = true;
        if (exists(buildNormalizedPath(c, runtimeName)))
            hasRuntime = true;
    }
    return hasMingw && hasRuntime;
}

void main(string[] args) {
    string dcompiler = "dmd";
    string rootOverride;
    string ccOverride;
    string workerModel;
    bool docsOnly;

    foreach (arg; args[1 .. $]) {
        if (arg == "--help" || arg == "-h") {
            usage();
            return;
        } else if (arg == "-O") {
            optimize = true;
        } else if (arg == "--force") {
            force = true;
        } else if (arg == "--docs-only") {
            docsOnly = true;
        } else if (arg.startsWith("--dcompiler=")) {
            dcompiler = arg["--dcompiler=".length .. $];
        } else if (arg.startsWith("--cc=")) {
            ccOverride = arg["--cc=".length .. $];
        } else if (arg.startsWith("--root=")) {
            rootOverride = arg["--root=".length .. $];
        } else if (arg.startsWith("--worker-model=")) {
            workerModel = arg["--worker-model=".length .. $];
        } else {
            die("unknown option: " ~ arg);
        }
    }

    osName = detectOS();
    osDir = osName;
    docsOnlyMode = docsOnly;
    selfExe = absolutePath(args[0]);

    root = rootOverride.length > 0 ? absolutePath(rootOverride) : findRepoRoot(args[0]);
    if (root.length == 0 || !exists(root))
        die("cannot locate repository root; pass --root=DIR");

    hostDmd = findOnPath(dcompiler);
    if (hostDmd.length == 0)
        die("host D compiler not found: " ~ dcompiler);
    hostCompilerKind = compilerKind(hostDmd);
    if (optimize && hostCompilerKind == "dmd") {
        string ldc = findOnPath("ldc2");
        if (ldc.length == 0)
            ldc = findOnPath("ldmd2");
        if (ldc.length == 0)
            die("-O requires ldc; pass --dcompiler=ldc2");
        writeln("note: -O uses ldc for the host compiler: " ~ ldc);
        hostDmd = ldc;
        hostCompilerKind = "ldc";
    }
    cc = ccOverride.length > 0 ? ccOverride : findCCompiler();

    if (osName == "windows") {
        foreach (m; ["64", "32"])
            if (canHostBuildModel(m))
                targetModels ~= m;
    }
    if (targetModels.length == 0)
        targetModels = [detectModel()];

    gen = buildNormalizedPath(root, "generated", "build_sdk");
    scratch = buildNormalizedPath(gen, "_build");
    stampDir = buildNormalizedPath(root, "generated", "build_sdk_stamps");
    cacheDir = buildNormalizedPath(root, "generated", "build_sdk_cache");
    srcDir = buildNormalizedPath(gen, "src");
    importDir = buildNormalizedPath(srcDir, "druntime", "import");

    if (workerModel.length > 0) {
        configureModel(workerModel);
        runModelStages();
        return;
    }

    if (docsOnly) {
        if (exists(scratch))
            rmdirRecurse(scratch);
        mkdirRecurse(scratch);
        mkdirRecurse(stampDir);
        step("build spec and docs");
        buildDocs();
        tidy();
        return;
    }

    if (force) {
        if (exists(gen))
            rmdirRecurse(gen);
        if (exists(stampDir))
            rmdirRecurse(stampDir);
    }
    if (exists(scratch))
        rmdirRecurse(scratch);
    mkdirRecurse(gen);
    mkdirRecurse(scratch);
    mkdirRecurse(srcDir);
    mkdirRecurse(stampDir);

    writeln("DMD SDK build");
    writeln("  root      : " ~ root);
    writeln("  output    : " ~ gen);
    writeln("  host D    : " ~ hostDmd);
    writeln("  targets   : " ~ osName ~ "/" ~ targetModels.join(", "));

    step("[1/9] prepare output directories");
    step("[2/9] publish SDK sources");
    string compilerRepo = exists(buildNormalizedPath(root, "compiler", "src", "dmd"))
        ? buildNormalizedPath(root, "compiler", "src")
        : buildNormalizedPath(root, "src");
    string phobosRepo = buildNormalizedPath(root, "phobos");
    bool havePhobosRepo = exists(buildNormalizedPath(phobosRepo, "std"));
    string[] publishDirs = [compilerRepo, buildNormalizedPath(root, "druntime")];
    if (havePhobosRepo)
        publishDirs ~= phobosRepo;
    string[] publishOutputs = [buildNormalizedPath(srcDir, "VERSION"),
        buildNormalizedPath(srcDir, "dmd"), buildNormalizedPath(srcDir, "druntime"),
        importDir];
    if (havePhobosRepo)
        publishOutputs ~= buildNormalizedPath(srcDir, "phobos");
    string publishSignature = pathSignature(["sources"], publishDirs,
        [buildNormalizedPath(root, "VERSION")]);
    if (upToDate("sources", publishSignature, publishOutputs)) {
        writeln("up to date: sources");
    } else {
        clearStamp("sources");
        publishSdkSources();
        publishDruntimeImports(buildNormalizedPath(root, "druntime", "src"), importDir);
        recordStamp("sources", publishSignature);
    }
    installSdkExtras();

    if (targetModels.length > 1) {
        runModelsParallel();
    } else {
        foreach (m; targetModels) {
            configureModel(m);
            runModelStages();
        }
    }

    step("build spec and docs");
    buildDocs();

    tidy();

    writeln("SDK built in " ~ gen);
    writeln("  sources  : " ~ srcDir);
    foreach (m; targetModels)
        writeln("  target   : " ~ buildNormalizedPath(gen, osDir, "bin" ~ m) ~
            " / " ~ buildNormalizedPath(gen, osDir, "lib" ~ m));
}
