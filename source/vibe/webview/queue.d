module vibe.webview.queue;
import core.sync.mutex : Mutex;

// Ownership of each item transfers to the consumer on successful push.
// The ring buffer keeps pending storage fixed and never shifts queued items.
package final class Mailbox(T) {
    private Mutex mutex;
    private T[] items;
    private size_t head;
    private size_t tail;
    private size_t count;
    private bool closed;

    this(size_t capacity = 256) {
        if (!capacity) throw new Exception("Mailbox capacity must be positive");
        items = new T[capacity];
        mutex = new Mutex;
    }

    bool push(T item) {
        synchronized (mutex) {
            if (closed || count == items.length) return false;
            items[tail] = item;
            if (++tail == items.length) tail = 0;
            ++count;
            return true;
        }
    }

    /// Take at most limit items in FIFO order. Only these items are removed.
    T[] drain(size_t limit = size_t.max) {
        synchronized (mutex) {
            auto n = count < limit ? count : limit;
            if (!n) return null;
            auto batch = new T[n];
            foreach (i; 0 .. n) {
                batch[i] = items[head];
                items[head] = T.init; // Release references in consumed slots.
                if (++head == items.length) head = 0;
            }
            count -= n;
            return batch;
        }
    }

    void close() {
        synchronized (mutex) {
            closed = true;
            items = null;
            head = tail = count = 0;
        }
    }
}

unittest {
    import std.exception : assertThrown;
    assertThrown(new Mailbox!int(0));
    auto q = new Mailbox!int(2);
    assert(q.push(1));
    assert(q.push(2));
    assert(!q.push(3));
    assert(q.drain() == [1, 2]);
    assert(q.push(4));
    q.close();
    q.close();
    assert(!q.push(5));
    assert(q.drain().length == 0);
}

unittest {
    auto q = new Mailbox!int(3);
    assert(q.push(1));
    assert(q.push(2));
    assert(q.push(3));
    assert(q.drain(0).length == 0);
    assert(!q.push(99));
    assert(q.drain(2) == [1, 2]);
    assert(q.push(4));
    assert(q.push(5));
    assert(!q.push(99));
    assert(q.drain(1) == [3]);
    assert(q.push(6));
    assert(q.drain(10) == [4, 5, 6]);
    assert(q.drain(1).length == 0);
    assert(q.push(7));
    assert(q.drain() == [7]);
}
