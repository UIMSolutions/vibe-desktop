module vibe.webview.widget_state;

/// Backend-thread state with optimistic revision checks.
/// T should be a value type without mutable reference members.
struct WidgetSnapshot(T) {
    ulong revision;
    T value;
}

final class WidgetState(T) {
    private T current;
    private ulong revision;

    this(T initial) {
        current = initial;
    }

    WidgetSnapshot!T snapshot() {
        return WidgetSnapshot!T(revision, current);
    }

    /// Reject stale updates without modifying the current state.
    bool update(ulong expectedRevision, T next) {
        if (expectedRevision != revision || revision == ulong.max)
            return false;
        current = next;
        ++revision;
        return true;
    }
}

unittest {
    struct Product {
        string name;
        long quantity;
        bool active;
    }
    auto state = new WidgetState!Product(Product("Notebook", 1, true));
    auto first = state.snapshot();
    assert(first.revision == 0 && first.value.quantity == 1);
    assert(state.update(first.revision, Product("Notebook", 2, false)));
    assert(!state.update(first.revision, Product("Stale", 99, true)));
    auto second = state.snapshot();
    assert(second.revision == 1 && second.value.quantity == 2 && !second.value.active);
    assert(first.value.quantity == 1);
}
