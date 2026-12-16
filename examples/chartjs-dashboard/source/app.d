module app;
import vibe.webview;
import vibe.webview.chartjs;
import vibe.webview.resources;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
URLRouter createRouter() {
    auto router = new URLRouter;
    auto assets = new ResourceRegistry;
    assets.addText("/", import("index.html"));
    assets.addText("/app.js", import("chart.umd.js") ~ "\n;\n" ~ import("app.js"));
    assets.addText("/style.css", import("tabler.min.css"));
    mountResources(router, assets);
    router.get("/api/chart", (HTTPServerRequest req, HTTPServerResponse res) {
        auto chart = ChartConfig(ChartKind.bar, ["Jan", "Feb", "Mar", "Apr"],
            [ChartSeries("Planned", [25.0, 30.0, 28.0, 40.0], ["#206bc4"]),
             ChartSeries("Completed", [22.0, 26.0, 25.0, 34.0], ["#2fb344"])]);
        res.writeBody(chart.toJson().toString(), "application/json");
    });
    router.get("/api/licenses", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(import("licenses.txt"), "text/plain");
    });
    return router;
}
void main() {
    DesktopSettings settings;
    settings.title = "Offline Chart.js dashboard";
    settings.port = 18791;
    (new DesktopApplication(settings, &createRouter)).run();
}
