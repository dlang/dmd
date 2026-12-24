// Stop-the-world collections on one thread must not fail while another thread
// is busy starting new threads. On Windows, GetThreadContext could fail for a
// thread suspended inside thread creation, making thread_suspendAll throw
// "Unable to load thread context" and leaving that thread suspended.
import core.atomic;
import core.memory;
import core.thread;
import core.time;

shared bool stop;
shared size_t collections;
shared size_t started;
__gshared Throwable collectorError;

// Fails the test instead of letting a deadlock hang the test run. It runs on a
// low-level thread, which stop-the-world collections don't suspend.
struct Watchdog
{
    void run() nothrow
    {
        import core.stdc.stdio : fflush, printf;
        import core.stdc.stdlib : _Exit;

        const deadline = MonoTime.currTime + 2.minutes;
        while (!atomicLoad(stop))
        {
            if (MonoTime.currTime >= deadline)
            {
                printf("suspend_thread_start: timed out after %zu thread starts and %zu collections\n",
                    atomicLoad(started), atomicLoad(collections));
                fflush(null);
                _Exit(1);
            }
            Thread.sleep(100.msecs);
        }
    }
}
__gshared Watchdog watchdog;

void main()
{
    auto watchdogThread = createLowLevelThread(&watchdog.run);

    auto collector = new Thread({
        try
        {
            while (!atomicLoad(stop))
            {
                GC.collect();
                atomicOp!"+="(collections, 1);
                // Back-to-back collections would hold the GC and thread locks
                // nearly all the time and starve the thread starting threads.
                Thread.sleep(Duration.zero);
            }
        }
        catch (Throwable e)
            collectorError = e;
    });
    collector.start();

    const deadline = MonoTime.currTime + 10.seconds;
    // The collector may get to run only after 2000 threads have been started.
    while ((atomicLoad(started) < 2000 || atomicLoad(collections) == 0) && MonoTime.currTime < deadline)
    {
        auto t = new Thread({});
        t.start();
        t.join();
        atomicOp!"+="(started, 1);
    }

    atomicStore(stop, true);
    collector.join();
    joinLowLevelThread(watchdogThread);

    if (collectorError !is null)
        throw collectorError;
    assert(atomicLoad(collections) > 0);
}
