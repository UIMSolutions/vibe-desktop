module app;

import vibe.desktop;
import vibe.desktop.resources;
import vibe.http.router : URLRouter;

URLRouter createRouter() {
    auto router = new URLRouter;
    auto assets = new ResourceRegistry;
    assets.addText("/", import("index.html"));
    assets.addText("/style.css", import("style.css"));
    assets.addText("/app.js", import("signature-pad.js") ~ "\n" ~ import("app.js"));
    mountResources(router, assets);
    return router;
}

void main() {
    DesktopSettings settings;
    settings.title = "Local signature pad";
    settings.port = 18797;
    (new DesktopApplication(settings, &createRouter)).run();
}
