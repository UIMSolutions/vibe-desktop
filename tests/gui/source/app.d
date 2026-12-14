module app;
import vibe.webview;
import vibe.vibe;
import vibe.http.router : URLRouter;
import std.json : JSONValue, JSONType;
import std.stdio : writeln;
import std.conv : to;

JSONValue echo(JSONValue args) { return args; }
JSONValue fail(JSONValue args) { throw new Exception("expected failure"); }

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
    let rejected = false;
    try { await asyncFail(); } catch(e) { rejected = String(e) === "Native operation failed"; }
    check(rejected, "async rejection");
    const response = await fetch("/api/health");
    check(response.ok && await response.text() === "ok", "REST");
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

void main() {
    bool passed = false;
    DesktopSettings settings;
    settings.title = "Bridge integration test";
    settings.protectedMode = false; // Native bridge regression test.
    auto app = new DesktopApplication(settings, &createRouter);
    app.bind("syncHello", (args) => JSONValue("hello"));
    app.bindAsync("asyncEcho", &echo);
    app.bindAsync("asyncFail", &fail);
    app.run((view) {
        view.bind("finish", (args) {
            passed = args.array.length == 1 && args.array[0].type == JSONType.true_;
            view.terminate();
            return JSONValue(null);
        });
    });
    if (!passed) throw new Exception("GUI integration test failed");
    writeln("GUI integration test passed");
}
