module app;
import vibe.desktop;
import vibe.desktop.chartjs;
import vibe.desktop.chartwidgets;
import vibe.desktop.chartbuilder;
import vibe.desktop.chartexport;
import vibe.desktop.resources;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import std.string : replace;
ChartDashboard dashboard() {
    auto sales = barChart("delivery").title("Monthly delivery")
        .labels(["Jan", "Feb", "Mar", "Apr"])
        .series("Planned", [25.0, 30.0, 28.0, 40.0], ["#206bc4"])
        .series("Completed", [22.0, 26.0, 25.0, 34.0], ["#2fb344"])
        .horizontal().stacked().axes("Deliveries", "Month").build();
    auto trend = ChartConfig(ChartKind.line, ["Jan", "Feb", "Mar", "Apr"],
        [ChartSeries("Completed", [22.0, 26.0, 25.0, 34.0], ["#2fb344"])]);
    return ChartDashboard([
        ChartCard(sales),
        ChartCard(ChartWidget("trend", "Delivery trend", trend.toJson(), true)),
        ChartCard(ChartWidget("mix", "Plan and actual", mixedChart(["Jan", "Feb"],
            [MixedSeries(ChartKind.bar, ChartSeries("Actual", [22.0, 26.0], ["#206bc4"])),
             MixedSeries(ChartKind.line, ChartSeries("Plan", [25.0, 30.0], ["#2fb344"]))]))),
        ChartCard(ChartWidget("points", "Measurements", scatterChart([
            ScatterSeries("Samples", [ChartPoint(1, 2), ChartPoint(2, 4), ChartPoint(3, 5)], "#206bc4")])))
    ]);
}
URLRouter createRouter() {
    auto router = new URLRouter;
    auto assets = new ResourceRegistry;
    assets.addText("/", import("index.html").replace("<!--CHARTS-->", dashboard().render()));
    assets.addText("/app.js", import("chart.umd.js") ~ "\n;\n" ~ import("app.js"));
    assets.addText("/style.css", import("tabler.min.css"));
    mountResources(router, assets);
    router.get("/api/chart", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(dashboard().cards[0].widget.config.toString(), "application/json");
    });
    router.get("/api/dashboard", (HTTPServerRequest req, HTTPServerResponse res) {
        auto model = dashboard();
        res.writeBody(model.toJson().toString(), "application/json");
    });
    router.get("/api/chart.csv", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(chartCsv(dashboard().cards[0].widget.config), "text/csv; charset=utf-8");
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
