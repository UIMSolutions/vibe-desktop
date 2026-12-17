module vibe.webview.chartbuilder;
import vibe.webview.chartjs;
import vibe.webview.chartoptions;
import vibe.webview.chartwidgets;
import std.json : JSONValue;

/// Value-returning builder. Each operation returns a new builder; use chaining.
struct ChartBuilder {
    private string widgetId;
    private string heading;
    private ChartConfig config;
    private CartesianOptions options;
    private bool useOptions;

    this(string id, ChartKind kind) {
        widgetId = id;
        config.kind = kind;
    }
    ChartBuilder title(string value) {
        auto next = this;
        next.heading = value;
        return next;
    }
    ChartBuilder labels(string[] values) {
        auto next = this;
        next.config.labels = values.dup;
        return next;
    }
    ChartBuilder series(string name, double[] values, string[] colors = []) {
        auto next = this;
        next.config.series = config.series ~ ChartSeries(name, values.dup, colors.dup);
        return next;
    }
    ChartBuilder stacked(bool enabled = true) {
        auto next = this;
        next.useOptions = true;
        next.options.stacked = enabled;
        return next;
    }
    ChartBuilder horizontal(bool enabled = true) {
        auto next = this;
        next.useOptions = true;
        next.options.orientation = enabled ? ChartOrientation.horizontal : ChartOrientation.vertical;
        return next;
    }
    ChartBuilder axes(string x, string y) {
        auto next = this;
        next.useOptions = true;
        next.options.xTitle = x;
        next.options.yTitle = y;
        return next;
    }
    JSONValue toJson() {
        auto json = config.toJson();
        return useOptions ? options.apply(json) : json;
    }
    ChartWidget build() {
        auto widget = ChartWidget(widgetId, heading, toJson());
        widget.validate();
        return widget;
    }
}
ChartBuilder barChart(string id) { return ChartBuilder(id, ChartKind.bar); }
ChartBuilder lineChart(string id) { return ChartBuilder(id, ChartKind.line); }

unittest {
    import std.exception : assertThrown;
    auto base = barChart("sales").title("Sales").labels(["A", "B"]);
    auto first = base.series("Actual", [1.0, 2.0]);
    auto second = first.series("Plan", [2.0, 3.0]).stacked().horizontal();
    assert(first.toJson()["data"]["datasets"].array.length == 1);
    auto widget = second.build();
    assert(widget.id == "sales");
    assert(widget.config["data"]["datasets"].array.length == 2);
    assert(widget.config["options"]["indexAxis"].str == "y");
    assertThrown(base.build());
}
