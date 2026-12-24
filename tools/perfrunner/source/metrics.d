module metrics;

import std.algorithm : count, min;
import std.conv : to;
import std.datetime.stopwatch : AutoStart, StopWatch;
import std.file : copy, exists, getSize, remove;
import std.path : buildPath, dirName;
import std.regex : ctRegex, matchFirst;

import std.process : Config, execute;

import cachegrind : instructions;
import timetrace : Trace, collectTrace;

struct MetricDef
{
    string id;
    string label;
    string unit;
    string method;
}

// Some initial metrics to measure will add more later
immutable MetricDef[] initials = [
    MetricDef("compile_hello_debug_instr",    "compile hello.d (instr)",        "count", "cachegrind"),
    MetricDef("compile_hello_release_instr",  "compile hello.d -O -release (instr)", "count", "cachegrind"),
    MetricDef("compile_phobos_instr",         "compile Phobos (instr)",         "count", "cachegrind"),
    MetricDef("compile_phobos_codegen_instr", "compile Phobos codegen (instr)", "count", "cachegrind"),
    MetricDef("compile_vibed_instr",          "compile vibe.d (instr)",         "count", "cachegrind"),
    MetricDef("compile_ctregex_instr",        "compile ctRegex tests (instr)",  "count", "cachegrind"),
    MetricDef("compile_aaenum_instr",         "compile enum AA lookups (instr)", "count", "cachegrind"),
    MetricDef("dmd_binary_size",              "dmd binary size (stripped)",     "bytes", "stat"),
    MetricDef("hello_binary_size",            "hello binary size (stripped)",   "bytes", "stat"),
    MetricDef("phobos_lib_size",              "Phobos -lib archive size",       "bytes", "stat"),
    MetricDef("phobos_lib_members",           "Phobos -lib archive members",    "members", "stat"),
    MetricDef("hello_max_rss",                "peak RSS (compile hello.d)",     "kb",    "time -v"),
    MetricDef("phobos_max_rss",               "peak RSS (compile Phobos)",      "kb",    "time -v"),
    MetricDef("vibed_max_rss",                "peak RSS (compile vibe.d)",      "kb",    "time -v"),
    MetricDef("ctregex_max_rss",              "peak RSS (compile ctRegex tests)", "kb",  "time -v"),
    MetricDef("aaenum_max_rss",               "peak RSS (compile enum AA lookups)", "kb", "time -v"),
    MetricDef("hello_page_faults",            "page faults (compile hello.d)",  "faults", "time -v"),
    MetricDef("phobos_page_faults",           "page faults (compile Phobos)",   "faults", "time -v"),
    MetricDef("vibed_page_faults",            "page faults (compile vibe.d)",   "faults", "time -v"),
    MetricDef("ctregex_page_faults",          "page faults (compile ctRegex tests)", "faults", "time -v"),
];

immutable selfBuild = MetricDef("dmd_self_build_wall", "compile dmd itself (wall)", "ms", "wall");

enum phobosFlags = ["-i=std", "-preview=dip1000"];
enum ctregexFlags = ["-unittest"];
enum ctregexTests = buildPath("std", "regex", "internal", "tests.d");

struct Traces
{
    Trace hello;
    Trace phobos;
    Trace ctregex;
}

// Measure every metric for one dmd binary. `tag` ("base"/"head")
// keeps the two runs' temp files apart
long[string] measure(string dmd, string workload, string phobos,
    string vibed, string[] vibedFlags, string tmp, string tag)
{
    auto stdPackage = buildPath(phobos, "std", "package.d");
    // Unlike a dub build, which compiles one package per invocation, this pulls
    // the whole vibe.d tree into a single compile.
    auto vibeFlags = "-i" ~ vibedFlags;
    auto phobosInstr = instructions(dmd, phobosFlags, stdPackage, tmp, tag ~ "-phobos");
    auto phobosFrontend = instructions(dmd, "-o-" ~ phobosFlags, stdPackage, tmp, tag ~ "-phobos-fe");
    auto helloTime = timeV(dmd, [], workload, tmp, tag);
    auto phobosTime = timeV(dmd, phobosFlags, stdPackage, tmp, tag ~ "-phobos");
    auto vibedTime = timeV(dmd, vibeFlags, vibed, tmp, tag ~ "-vibed");
    auto ctregex = buildPath(phobos, ctregexTests);
    auto ctregexTime = timeV(dmd, ctregexFlags, ctregex, tmp, tag ~ "-ctregex");
    auto aaenum = buildPath(workload.dirName, "aaenum.d");
    auto aaenumTime = timeV(dmd, [], aaenum, tmp, tag ~ "-aaenum");
    auto phobosLib = buildLib(dmd, phobosFlags, stdPackage, tmp, tag ~ "-phobos");
    return [
        "compile_hello_debug_instr":    instructions(dmd, [], workload, tmp, tag ~ "-dbg"),
        "compile_hello_release_instr":  instructions(dmd, ["-O", "-release"], workload, tmp, tag ~ "-rel"),
        "compile_phobos_instr":         phobosInstr,
        "compile_phobos_codegen_instr": phobosInstr - phobosFrontend,
        "compile_vibed_instr":          instructions(dmd, vibeFlags, vibed, tmp, tag ~ "-vibed"),
        "compile_ctregex_instr":        instructions(dmd, ctregexFlags, ctregex, tmp, tag ~ "-ctregex"),
        "compile_aaenum_instr":         instructions(dmd, [], aaenum, tmp, tag ~ "-aaenum"),
        "dmd_binary_size":              strippedSize(dmd, buildPath(tmp, tag ~ "-dmd")),
        "hello_binary_size":            helloSize(dmd, workload, tmp, tag),
        "phobos_lib_size":              getSize(phobosLib),
        "phobos_lib_members":           libMembers(phobosLib),
        "hello_max_rss":                parseMaxRss(helloTime),
        "phobos_max_rss":               parseMaxRss(phobosTime),
        "vibed_max_rss":                parseMaxRss(vibedTime),
        "ctregex_max_rss":              parseMaxRss(ctregexTime),
        "aaenum_max_rss":               parseMaxRss(aaenumTime),
        "hello_page_faults":            parsePageFaults(helloTime),
        "phobos_page_faults":           parsePageFaults(phobosTime),
        "vibed_page_faults":            parsePageFaults(vibedTime),
        "ctregex_page_faults":          parsePageFaults(ctregexTime),
    ];
}

// -ftime-trace phase times for hello, phobos and the ctRegex tests
Traces collectTraces(string dmd, string workload, string phobos, string tmp, string tag)
{
    auto stdPackage = buildPath(phobos, "std", "package.d");
    return Traces(
        collectTrace(dmd, [], workload, tmp, tag ~ "-hello"),
        collectTrace(dmd, phobosFlags, stdPackage, tmp, tag ~ "-phobos"),
        collectTrace(dmd, ctregexFlags, buildPath(phobos, ctregexTests), tmp, tag ~ "-ctregex"));
}

// Wall time (ms) for the host compiler to build dmd at `src`, min of 3 runs.
long selfBuildMs(string src, string hostDmd)
{
    auto cmd = [buildPath(src, "generated", "build"), "dmd", "HOST_DMD=" ~ hostDmd,
        "BUILD=debug", "ENABLE_LTO=0", "-j1", "--force"];
    long best = long.max;
    foreach (_; 0 .. 3)
    {
        auto sw = StopWatch(AutoStart.yes);
        auto r = execute(cmd, null, Config.none, size_t.max, src);
        if (r.status != 0)
            throw new Exception("self build failed:\n" ~ r.output);
        best = min(best, sw.peek.total!"msecs");
    }
    return best;
}

// Byte size of `binary`
private long strippedSize(string binary, string copyPath)
{
    if (exists(copyPath))
        remove(copyPath);
    copy(binary, copyPath);
    strip(copyPath);
    return getSize(copyPath);
}

// Compile the workload to an executable and its size in bytes
private long helloSize(string dmd, string workload, string tmp, string tag)
{
    auto exe = buildPath(tmp, tag ~ "-hello");
    auto r = execute([dmd, workload, "-of=" ~ exe]);
    if (r.status != 0)
        throw new Exception("compiling hello executable failed:\n" ~ r.output);
    strip(exe);
    return getSize(exe);
}

// Compile the workload with -lib and return the archive's path
private string buildLib(string dmd, string[] dflags, string workload, string tmp, string tag)
{
    auto lib = buildPath(tmp, tag ~ ".a");
    auto r = execute([dmd, "-lib"] ~ dflags ~ [workload, "-of=" ~ lib]);
    if (r.status != 0)
        throw new Exception("compiling with -lib failed:\n" ~ r.output);
    return lib;
}

// Number of members in archive `lib`
private long libMembers(string lib)
{
    auto t = execute(["ar", "t", lib]);
    if (t.status != 0)
        throw new Exception("ar t failed:\n" ~ t.output);
    return t.output.count('\n');
}

private void strip(string path)
{
    auto r = execute(["strip", path]);
    if (r.status != 0)
        throw new Exception("strip failed:\n" ~ r.output);
}

// `/usr/bin/time -v` report of compiling the workload, for peak RSS and page faults
private string timeV(string dmd, string[] dflags, string workload, string tmp, string tag)
{
    auto obj = buildPath(tmp, tag ~ "-rss.o");
    auto cmd = ["/usr/bin/time", "-v", dmd, "-c"] ~ dflags ~ [workload, "-of=" ~ obj];
    auto r = execute(cmd);
    if (r.status != 0)
        throw new Exception("/usr/bin/time failed:\n" ~ r.output);
    return r.output;
}

private enum rssRe = ctRegex!(`Maximum resident set size \(kbytes\):\s+(\d+)`);
private enum faultsRe = ctRegex!(`Minor \(reclaiming a frame\) page faults:\s+(\d+)`);

// Pull the max-RSS value (KiB) out of `/usr/bin/time -v` output.
long parseMaxRss(string output)
{
    auto m = matchFirst(output, rssRe);
    if (m.empty)
        throw new Exception("could not parse max RSS");
    return m[1].to!long;
}

long parsePageFaults(string output)
{
    auto m = matchFirst(output, faultsRe);
    if (m.empty)
        throw new Exception("could not parse page faults");
    return m[1].to!long;
}

unittest
{
    auto sample = "\tMaximum resident set size (kbytes): 184320\n"
        ~ "\tMinor (reclaiming a frame) page faults: 192744\n";
    assert(parseMaxRss(sample) == 184320);
    assert(parsePageFaults(sample) == 192744);
}
