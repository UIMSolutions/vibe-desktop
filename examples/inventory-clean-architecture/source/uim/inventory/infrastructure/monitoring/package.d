module uim.inventory.infrastructure.monitoring;

import std.json : JSONValue;

/// Request metrics and a bounded recent-event log. Owned by the backend
/// thread (created inside the router factory), therefore unsynchronized.
final class RequestMetrics {
    private ulong total;
    private ulong failed;
    private ulong[string] perRoute;
    private string[] recent;
    enum recentCapacity = 50;

    void request(string method, string path) {
        total++;
        auto key = method ~ " " ~ path;
        if (perRoute.length < 256 || (key in perRoute) !is null) perRoute[key]++;
    }

    void failure(string message) {
        failed++;
        event(message);
    }

    void event(string message) {
        import std.datetime.systime : Clock;
        if (recent.length == recentCapacity) recent = recent[1 .. $];
        recent ~= Clock.currTime.toISOExtString ~ " " ~ message;
    }

    JSONValue toJson() const {
        JSONValue routes = JSONValue(string[string].init);
        foreach (k, v; perRoute) routes[k] = v;
        return JSONValue(["total": JSONValue(total), "failed": JSONValue(failed),
            "routes": routes, "recent": JSONValue(recent.dup)]);
    }
}

unittest {
    auto m = new RequestMetrics;
    foreach (i; 0 .. 60) m.event("e");
    m.request("GET", "/api");
    m.failure("x");
    auto j = m.toJson();
    assert(j["total"].uinteger == 1 && j["failed"].uinteger == 1);
    assert(j["recent"].array.length == RequestMetrics.recentCapacity);
}
