module app;
import vibe.webview;
import vibe.webview.resources;
import vibe.webview.graphics;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import std.json : parseJSON;

URLRouter createRouter() {
    auto router = new URLRouter;
    auto assets = new ResourceRegistry;
    assets.addText("/", import("index.html"));
    assets.addText("/app.js", import("app.js"));
    assets.addText("/style.css", import("style.css"));
    mountResources(router, assets);
    router.post("/api/graphics", (HTTPServerRequest req, HTTPServerResponse res) {
        try {
            auto caps = GraphicsCapabilities.fromJSON(parseJSON(req.form["capabilities"]));
            res.writeBody(caps.preferred3D(), "text/plain");
        } catch (Exception) {
            res.statusCode = 400;
            res.writeBody("Invalid capabilities", "text/plain");
        }
    });
    return router;
}
void main() {
    DesktopSettings settings;
    settings.title = "2D warehouse graphics";
    settings.port = 18776;
    (new DesktopApplication(settings, &createRouter)).run();
}
