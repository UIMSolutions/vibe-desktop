module app;
import vibe.webview;
import vibe.vibe;
import vibe.http.router : URLRouter;
import std.json : JSONValue;
import std.stdio : writeln, stdout;
import std.exception : assertThrown;

URLRouter createRouter() {
    auto router = new URLRouter;
    router.get("/", (req, res) {
        res.writeBody(`<!doctype html><meta charset="utf-8"><script src="/app.js" defer></script>`, "text/html; charset=utf-8");
    });
    router.get("/app.js", (req, res) {
        res.writeBody(`
(async () => {
    const check = (v, msg) => { if (!v) throw new Error(msg); };
    const token = location.hash.slice(1);
    history.replaceState(null, "", "/");
    try {
        check(/^[0-9a-f]{64}$/.test(token), "token format");
        const headers = {"X-Desktop-Token": token};
        check((await fetch("/api/check")).status === 401, "missing token");
        check((await fetch("/api/check", {headers: {"X-Desktop-Token": "0".repeat(64)}})).status === 401, "wrong token");
        const ok = await fetch("/api/check", {headers});
        check(ok.status === 200 && await ok.text() === "ok", "valid token");
        check(ok.headers.get("Content-Security-Policy")?.includes("default-src 'none'"), "CSP");
        check(ok.headers.get("Cache-Control") === "no-store", "cache");
        check(typeof window.testNative === "undefined", "native binding");
        check((await fetch("/api/check", {method:"POST", headers})).status === 200, "same-origin POST");
        const popup = window.open("http://127.0.0.1:18767/popup", "_blank");
        if (popup) popup.close();
        location.href = "http://127.0.0.1:18767/external";
        await new Promise(resolve => setTimeout(resolve, 750));
        check(location.origin === "http://127.0.0.1:18766", "external navigation");
        await fetch("/api/result", {method:"POST", headers, body:"pass"});
    } catch (e) {
        console.error(String(e));
        await fetch("/api/failure", {method:"POST", headers:{"X-Desktop-Token":token}});
    }
})();
`, "application/javascript; charset=utf-8");
    });
    router.get("/api/check", (req, res) { res.writeBody("ok", "text/plain"); });
    router.post("/api/check", (req, res) { res.writeBody("ok", "text/plain"); });
    router.post("/api/result", (HTTPServerRequest req, HTTPServerResponse res) {
        // The browser calls this route only after all checks pass.
        writeln("PROTECTED_BROWSER_PASS");
        stdout.flush();
        res.writeBody("ok", "text/plain");
    });
    router.post("/api/failure", (HTTPServerRequest req, HTTPServerResponse res) {
        writeln("PROTECTED_BROWSER_FAIL");
        stdout.flush();
        res.writeBody("failed", "text/plain");
    });
    return router;
}

void main() {
    DesktopSettings settings;
    settings.port = 18766;
    auto app = new DesktopApplication(settings, &createRouter);
    assertThrown(app.bind("testNative", (args) => JSONValue("not allowed")));
    app.run();
}
