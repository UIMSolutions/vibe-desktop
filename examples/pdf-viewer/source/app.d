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
    assets.addText("/pdf.mjs", import("pdf.mjs"));
    assets.addText("/pdf.worker.mjs", import("pdf.worker.mjs"));
    assets.addText("/api/pdf-license", import("pdf-license.txt"), "text/plain");
    mountResources(router, assets);
    return router;
}

void main() {
    DesktopSettings settings;
    settings.title = "Offline PDF Viewer";
    settings.port = 18792;
    (new DesktopApplication(settings, &createRouter)).run();
}
