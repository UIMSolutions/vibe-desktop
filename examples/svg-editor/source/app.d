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
    
    return router;
}
void main() {
    DesktopSettings settings;
    settings.title = "Offline SVG Process Editor";
    settings.port = 18779;
    (new DesktopApplication(settings, &createRouter)).run();
}
