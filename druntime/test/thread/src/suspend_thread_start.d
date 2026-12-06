// Stop-the-world collections on one thread must not fail while another thread
// is busy starting new threads. On Windows, GetThreadContext could fail for a
// thread suspended inside thread creation, making thread_suspendAll throw
// "Unable to load thread context" and leaving that thread suspended.
import core.atomic;
import core.memory;
import core.thread;

shared bool stop;
shared size_t collections;
__gshared Throwable collectorError;

void main()
{
    auto collector = new Thread({
        try
        {
            while (!atomicLoad(stop))
            {
                GC.collect();
                atomicOp!"+="(collections, 1);
            }
        }
        catch (Throwable e)
            collectorError = e;
    });
    collector.start();

    foreach (i; 0 .. 2000)
    {
        auto t = new Thread({});
        t.start();
        t.join();
    }

    atomicStore(stop, true);
    collector.join();

    if (collectorError !is null)
        throw collectorError;
    assert(atomicLoad(collections) > 0);
}
