module app;
import vibe.webview;
import vibe.webview.resources;
import vibe.http.router : URLRouter;

URLRouter createRouter() {
    auto router = new URLRouter;
    auto assets = new ResourceRegistry;
    assets.addText("/", import("index.html"));
    assets.addText("/app.js", import("app.js"));
    assets.addText("/style.css", import("style.css"));
    mountResources(router, assets);
    import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
    router.get("/api/metrics", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(`{"months":["Jan","Feb","Mar","Apr","May","Jun"],"planned":[25,30,28,40,45,48],"completed":[22,26,25,34,41,43]}`, "application/json");
    });
    router.get("/api/licenses", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(import("licenses.txt"), "text/plain");
    });
    return router;
}
void main() {
    DesktopSettings settings;
    settings.title = "Offline ECharts Dashboard";
    settings.port = 18780;
    (new DesktopApplication(settings, &createRouter)).run();
}
