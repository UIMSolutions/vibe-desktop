module app;
import vibe.webview;
import vibe.webview.resources;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import std.stdio : writeln, stdout;

URLRouter createRouter() {
    auto router = new URLRouter;
    auto resources = new ResourceRegistry;
    resources.addText("/", "<!doctype html><meta charset=\"utf-8\"><script type=\"module\" src=\"/app.js\"></script>");
    resources.addText("/app.js", import("test.mjs"));
    resources.addText("/office.mjs", import("office.mjs"));
    resources.addText("/presentation.mjs", import("presentation.mjs"));
    resources.addText("/api/fixtures", import("fixtures.json"), "application/json");
    mountResources(router, resources);
    router.post("/api/pass", (HTTPServerRequest req, HTTPServerResponse res) {
        writeln("OFFICE_PREVIEW_PASS"); stdout.flush();
        res.writeBody("ok", "text/plain");
    });
    router.post("/api/fail", (HTTPServerRequest req, HTTPServerResponse res) {
        writeln("OFFICE_PREVIEW_FAIL"); stdout.flush();
        res.writeBody("failed", "text/plain");
    });
    return router;
}
void main() {
    DesktopSettings settings;
    settings.port = 18794;
    (new DesktopApplication(settings, &createRouter)).run();
}
