// https://github.com/dlang/dmd/issues/24621
// A thread suspended by a GC collection must keep its errno.
import core.atomic;
import core.memory;
import core.stdc.errno;
import core.thread;

shared bool ready, done;

void main()
{
    int seen;
    auto t = new Thread({
        errno = ENOENT;
        atomicStore(ready, true);
        while (!atomicLoad(done)) {} // keep running, so the collection suspends this thread
        seen = errno;
    });
    t.start();
    while (!atomicLoad(ready)) {}
    GC.collect();
    atomicStore(done, true);
    t.join();
    assert(seen == ENOENT);
}
