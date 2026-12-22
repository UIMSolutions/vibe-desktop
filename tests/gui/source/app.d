module app;
import vibe.webview;
import vibe.vibe;
import vibe.http.router : URLRouter;
import std.json : JSONValue, JSONType;
import std.stdio : writeln;
import std.conv : to;
import std.exception : assertThrown;
import core.atomic : atomicLoad, atomicStore;
import core.thread : Thread;
import core.time : msecs;

JSONValue echo(JSONValue args) { return args; }
JSONValue fail(JSONValue args) { throw new Exception("expected failure"); }

shared bool cancellableStarted;
shared bool cancellationObserved;

JSONValue cancellableWait(JSONValue args, BackendCancellationToken token) {
    atomicStore(cancellableStarted, true);
    foreach (i; 0 .. 2000) {
        if (token.isCancellationRequested) {
            atomicStore(cancellationObserved, true);
            return JSONValue(null);
        }
        Thread.sleep(5.msecs); // Deliberately keep this test job active until GUI shutdown.
    }
    throw new Exception("Test did not receive shutdown signal");
}

void serve(HTTPServerRequest req, HTTPServerResponse res) {
        if (req.path == "/api/health") {
            res.writeBody("ok", "text/plain");
        } else if (req.path == "/") {
            res.writeBody(`<!doctype html><meta charset="utf-8">
<script>
window.addEventListener("load", async () => {
  let ok = false;
  try {
    const check = (v, msg) => { if (!v) throw new Error(msg); };
    check(await syncHello() === "hello", "sync");
    const values = await Promise.all([asyncEcho(1), asyncEcho("two"), asyncEcho({a:3})]);
    check(JSON.stringify(values) === '[ [1], ["two"], [{"a":3}] ]'.replace(/ /g,""), "async echo");
    const burst = await Promise.all(Array.from({length: 40}, (_, i) => asyncEcho(i)));
    check(burst.length === 40 && burst.every((v, i) => v.length === 1 && v[0] === i), "multi-batch echo");
    let rejected = false;
    try { await asyncFail(); } catch(e) { rejected = String(e) === "Native operation failed"; }
    check(rejected, "async rejection");
    const response = await fetch("/api/health");
    check(response.ok && await response.text() === "ok", "REST");
    cancellableWait().catch(() => {});
    let started = false;
    for (let i = 0; i < 500; ++i) {
      if (await hasCancellableStarted()) { started = true; break; }
      await new Promise(resolve => setTimeout(resolve, 10));
    }
    check(started, "cancellable backend handler entered");
    ok = true;
  } catch(e) { console.error(e); }
  await finish(ok);
});
</script>`, "text/html; charset=utf-8");
        } else {
            res.statusCode = 404;
            res.writeBody("not found", "text/plain");
        }
}

URLRouter createRouter() {
    auto router = new URLRouter;
    router.get("/", &serve);
    router.get("/api/health", &serve);
    return router;
}

JSONValue stopBackendUnexpectedly(JSONValue args) {
    exitEventLoop(false);
    return JSONValue(null);
}

void serveBackendFailure(HTTPServerRequest req, HTTPServerResponse res) {
    res.writeBody(`<!doctype html><meta charset="utf-8">
<script>window.addEventListener("load", () => { stopBackend(); });</script>`,
        "text/html; charset=utf-8");
}

void testBackendFailure() {
    import std.algorithm.searching : canFind;
    bool reported;
    try {
        runDesktop("Unexpected backend exit", 18766, &serveBackendFailure,
            (view) { view.bindAsync("stopBackend", &stopBackendUnexpectedly); });
    } catch (Exception e) {
        reported = e.msg.canFind("Backend runtime failure: Backend event loop exited unexpectedly");
    }
    assert(reported, "Unexpected backend exit was not propagated");
}

void main() {
    bool passed = false;
    WebView savedView;
    DesktopSettings settings;
    settings.title = "Bridge integration test";
    settings.protectedMode = false; // Native bridge regression test.
    settings.backendQueueCapacity = 64;
    settings.backendBatchSize = 7;
    settings.backendPollIntervalMs = 10;
    auto app = new DesktopApplication(settings, &createRouter);
    app.bind("syncHello", (args) => JSONValue("hello"));
    app.bindAsync("asyncEcho", &echo);
    app.bindAsync("asyncFail", &fail);
    app.bindCancellableAsync("cancellableWait", &cancellableWait);
    app.bind("hasCancellableStarted", (args) => JSONValue(atomicLoad(cancellableStarted)));
    app.run((view) {
        savedView = view;
        assertThrown(view.close());
        assertThrown(view.run());
        assertThrown(view.bind("", (args) => JSONValue(null)));
        assertThrown(view.bind("invalid\0name", (args) => JSONValue(null)));
        assertThrown(view.bind("nullHandler", null));
        assertThrown(view.bindAsync("nullAsync", null));
        assertThrown(view.bindCancellableAsync("nullCancellable", null));
        view.bind("finish", (args) {
            assertThrown(view.close());
            assertThrown(view.run());
            passed = args.array.length == 1 && args.array[0].type == JSONType.true_;
            view.terminate();
            return JSONValue(null);
        });
    });
    if (!passed) throw new Exception("GUI integration test failed");
    assert(atomicLoad(cancellationObserved), "Active backend handler did not observe shutdown");
    assert(savedView !is null);
    savedView.close(); // idempotent after DesktopApplication cleanup
    assertThrown(savedView.title("closed"));
    assertThrown(savedView.run());
    assertThrown(savedView.terminate());
    assertThrown(savedView.bind("closed", (args) => JSONValue(null)));
    assertThrown(savedView.bindAsync("closedAsync", &echo));
    testBackendFailure();
    writeln("GUI integration test passed");
}
