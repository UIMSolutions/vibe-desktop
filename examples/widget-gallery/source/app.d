module app;
import vibe.webview;
import vibe.webview.widgets;
import vibe.webview.resources;
import vibe.http.router : URLRouter;
import vibe.vibe;

URLRouter createRouter() {
    auto resources = new ResourceRegistry;
    resources.addText("/style.css", import("tabler.min.css"));
    resources.addText("/app.js", widgetEventScript);
    resources.addText("/", widgetPage("Widget gallery", stack(
        metric("Products", "128"),
        card("Controls", eventButton("Save", "save"), eventStatus("Ready"), button("Unavailable", Tone.secondary, true),
            badge("Active", Tone.success), textInput("Name", "name")),
        card("Status", alert("All systems ready", Tone.success), progress(75, "Completion")),
        card("Inventory", table(["Product", "Status"], [["Server", "Ready"], ["Client", "Pending"]]))
    ), true), "text/html; charset=utf-8");
    auto router = new URLRouter;
    mountResources(router, resources);
    router.post("/api/widgets/action/save", (req, res) {
        res.writeBody("Save action received", "text/plain");
    });
    return router;
}

void main() {
    DesktopSettings settings;
    settings.title = "Tabler widget gallery";
    settings.port = 18791;
    (new DesktopApplication(settings, &createRouter)).run();
}
