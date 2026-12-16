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
    router.get("/api/model", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(cast(const(ubyte)[]) import("sample.glb"), "model/gltf-binary");
    });
    router.get("/api/licenses", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(import("three-license.txt"), "text/plain");
    });
    return router;
}

void main() {
    DesktopSettings settings;
    settings.title = "Offline 3D Model Viewer";
    settings.port = 18778;
    (new DesktopApplication(settings, &createRouter)).run();
}
