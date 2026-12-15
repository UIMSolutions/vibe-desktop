module app;
import vibe.webview;
import vibe.webview.resources;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;

URLRouter createRouter() {
    auto router = new URLRouter;
    auto assets = new ResourceRegistry;
    assets.addText("/", import("index.html"));
    assets.addText("/app.js", import("app.js"));
    assets.addText("/style.css", import("style.css"));
    mountResources(router, assets);
    router.get("/api/assembly", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(import("assembly.json"), "application/json");
    });
    router.get("/api/licenses", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(import("three-license.txt"), "text/plain");
    });
    return router;
}
void main() {
    DesktopSettings settings;
    settings.title = "Neko Assembly Viewer";
    settings.port = 18781;
    (new DesktopApplication(settings, &createRouter)).run();
}
