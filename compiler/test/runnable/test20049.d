// https://github.com/dlang/dmd/issues/20049
import core.memory : GC;

alias DisposeEvent = void delegate(Object) nothrow;
extern (C) void rt_attachDisposeEvent(Object h, DisposeEvent e);

class NoDtor {}

class WithDtor
{
    static size_t finalizedCount;
    static size_t disposedCount;

    void onDispose(Object) nothrow
    {
        ++disposedCount;
    }

    ~this()
    {
        synchronized (this) {}
        rt_attachDisposeEvent(this, &this.onDispose);
        ++finalizedCount;
    }
}

void testThreadBaseApi() @safe @nogc
{
    import core.thread : Thread;

    auto t = Thread.getThis();
    if (t is null)
        return;

    const origName = t.name;
    const origDaemon = t.isDaemon;
    const tid = t.id;
    assert(tid == t.id);

    t.name = "test20049";
    assert(t.name == "test20049");
    t.name = origName;
    assert(t.name == origName);

    t.isDaemon = !origDaemon;
    assert(t.isDaemon == !origDaemon);
    t.isDaemon = origDaemon;
    assert(t.isDaemon == origDaemon);
}

void testThreadBaseConcurrency()
{
    import core.atomic : atomicOp, atomicLoad;
    import core.thread : Thread;

    enum numWorkers = 4;
    enum numIters = 100;

    shared size_t ready;
    __gshared Thread[numWorkers] threads;

    foreach (idx; 0 .. numWorkers)
    {
        threads[idx] = new Thread(() {
            auto self = Thread.getThis();
            atomicOp!"+="(ready, 1);
            while (atomicLoad(ready) < numWorkers)
                Thread.yield();

            foreach (iter; 0 .. numIters)
            {
                // Concurrent property updates/reads across distinct Thread instances under slock.
                self.name = (iter & 1) ? "w1" : "w0";
                self.isDaemon = false;
                auto n = self.name;
                assert(n == "w0" || n == "w1");
                assert(self.id == self.id);

                // Cross-thread inspection while another thread may hold synchronized(other).
                auto peer = threads[(iter + 1) % numWorkers];
                if (peer !is null)
                {
                    auto pid = peer.id;
                    auto pname = peer.name;
                    auto pd = peer.isDaemon;
                    cast(void) pid;
                    cast(void) pname;
                    cast(void) pd;
                }

                // Interleave Thread.getAll() (which takes slock) and GC.collect() (GC lock -> slock).
                if ((iter % 25) == 0)
                    cast(void) Thread.getAll();
                if ((iter % 50) == 0)
                    GC.collect();
            }
        });
    }

    foreach (th; threads)
        th.start();

    // Hold per-object monitor externally on thread 0 while workers access properties via slock.
    synchronized (threads[0])
    {
        foreach (_; 0 .. 20)
        {
            cast(void) threads[0].id;
            cast(void) threads[0].name;
            cast(void) threads[0].isDaemon;
            Thread.yield();
        }
    }

    foreach (th; threads)
        th.join();
}

void main()
{
    assert(typeid(WithDtor).m_flags & TypeInfo_Class.ClassFlags.hasDtor);
    assert(!(typeid(NoDtor).m_flags & TypeInfo_Class.ClassFlags.hasDtor));

    // Deterministic cleanup of a WithDtor that synchronizes on `this` in ~this().
    auto wDet = new WithDtor;
    destroy(wDet);
    assert(WithDtor.finalizedCount == 1);
    assert(WithDtor.disposedCount == 1);

    // GC-driven cleanup of WithDtor monitors and NoDtor monitors.
    static size_t noDtorDisposed;

    pragma(inline, false) static void allocateGarbage()
    {
        foreach (_; 0 .. 32)
        {
            auto w = new WithDtor;
            auto n = new NoDtor;
            synchronized (n) {}
            assert(GC.getAttr(cast(void*) n) & GC.BlkAttr.FINALIZE);
            rt_attachDisposeEvent(n, (Object) nothrow { ++noDtorDisposed; });
        }
    }

    pragma(inline, false) static size_t clobberStack()
    {
        size_t[64] zeros = 0;
        size_t acc = 0;
        foreach (z; zeros)
            acc ^= z;
        return acc;
    }

    allocateGarbage();
    assert(clobberStack() == 0);
    GC.collect();

    assert(WithDtor.finalizedCount > 1);
    assert(WithDtor.disposedCount == WithDtor.finalizedCount);
    assert(noDtorDisposed > 0);

    testThreadBaseApi();
    testThreadBaseConcurrency();
}
