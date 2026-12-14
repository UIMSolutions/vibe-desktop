module vibe.webview.dispatcher;

import core.thread : Thread;
import core.sync.mutex : Mutex;

/// Jobs execute only on the owner thread. Use immutable captures or
/// explicitly synchronized shared state when transferring jobs.
alias GuiJob = void delegate();

final class GuiDispatcher {
    private Thread owner;
    private Mutex mutex;
    private GuiJob[] pending;
    private size_t capacity;
    private bool closed;
    private bool pumping;

    this(size_t capacity = 256) {
        if (!capacity) throw new Exception("Dispatcher capacity must be positive");
        this.capacity = capacity;
        owner = Thread.getThis();
        mutex = new Mutex;
    }

    /// Nonblocking enqueue, callable from worker threads.
    /// False means the job was not accepted.
    bool post(GuiJob job) {
        if (job is null) return false;
        synchronized (mutex) {
            if (closed || pending.length >= capacity) return false;
            pending ~= job;
            return true;
        }
    }

    private void checkOwner() {
        if (Thread.getThis() !is owner)
            throw new Exception("Dispatcher requires GUI owner thread");
    }

    /// Execute at most limit jobs; exceptions go to the owner-side handler.
    /// Call periodically from the GUI event loop, not from a backend fiber.
    size_t pump(size_t limit = 16, void delegate(Exception) onError = null) {
        checkOwner();
        if (pumping) return 0;
        pumping = true;
        scope(exit) pumping = false;
        size_t count;
        while (count < limit) {
            GuiJob job;
            synchronized (mutex) {
                if (closed || !pending.length) break;
                job = pending[0];
                pending = pending[1 .. $];
            }
            ++count;
            try { job(); }
            catch (Exception e) {
                if (onError !is null) onError(e);
                else throw e;
            }
        }
        return count;
    }

    /// Owner-only shutdown: reject new jobs and discard queued work.
    /// A currently executing job cannot be interrupted.
    void close() {
        checkOwner();
        synchronized (mutex) {
            closed = true;
            pending = null;
        }
    }
}

unittest {
    import std.exception : assertThrown;
    auto d = new GuiDispatcher(2);
    int calls;
    assert(d.post({ ++calls; }));
    assert(d.post({ ++calls; }));
    assert(!d.post({ ++calls; }));
    assert(d.pump(1) == 1 && calls == 1);
    assert(d.post({ throw new Exception("test"); }));
    int errors;
    assert(d.pump(2, (Exception e) { ++errors; }) == 2);
    assert(calls == 2 && errors == 1);
    assert(d.post({ ++calls; }));
    d.close();
    assert(d.pump() == 0 && calls == 2);
    assert(!d.post({ ++calls; }));
    assertThrown(new GuiDispatcher(0));
}
