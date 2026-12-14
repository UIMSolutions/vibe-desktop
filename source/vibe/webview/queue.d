module vibe.webview.queue;
import core.sync.mutex : Mutex;

// Ownership of each item transfers to the consumer on successful push.
package final class Mailbox(T) {
    private Mutex mutex;
    private T[] items;
    private size_t capacity;
    private bool closed;
    this(size_t capacity = 256) {
        if (!capacity) throw new Exception("Mailbox capacity must be positive");
        this.capacity = capacity;
        mutex = new Mutex;
    }
    bool push(T item) {
        synchronized (mutex) {
            if (closed || items.length >= capacity) return false;
            items ~= item;
            return true;
        }
    }
    T[] drain() {
        synchronized (mutex) {
            auto batch = items;
            items = null;
            return batch;
        }
    }
    void close() {
        synchronized (mutex) {
            closed = true;
            items = null;
        }
    }
}
///
unittest {
    auto q = new Mailbox!int(2);
    assert(q.push(1));
    assert(q.push(2));
    assert(!q.push(3));
    assert(q.drain() == [1, 2]);
    assert(q.push(4));
    q.close();
    assert(!q.push(5));
    assert(q.drain().length == 0);
}
