module vibe.webview.chartjs;
import std.json : JSONValue;
import std.math : isFinite;
import std.conv : to;

enum ChartKind { line, bar, pie, doughnut, radar, polarArea }
struct ChartSeries {
    string label;
    double[] values;
    string[] colors;
}
struct ChartConfig {
    ChartKind kind;
    string[] labels;
    ChartSeries[] series;
    JSONValue toJson() const {
        if (!series.length || !labels.length) throw new Exception("Chart data required");
        JSONValue[] datasets;
        foreach (ref const s; series) {
            if (s.values.length != labels.length) throw new Exception("Chart length mismatch");
            foreach (v; s.values) if (!isFinite(v)) throw new Exception("Non-finite chart value");
            JSONValue[string] item;
            item["label"] = JSONValue(s.label);
            item["data"] = JSONValue(s.values);
            if (s.colors.length) {
                if (s.colors.length != 1 && s.colors.length != labels.length)
                    throw new Exception("Chart color length mismatch");
                item["backgroundColor"] = s.colors.length == 1 ? JSONValue(s.colors[0]) : JSONValue(s.colors);
                item["borderColor"] = JSONValue(s.colors[0]);
            }
            datasets ~= JSONValue(item);
        }
        return JSONValue(["type": JSONValue(kind.to!string),
            "data": JSONValue(["labels": JSONValue(labels), "datasets": JSONValue(datasets)]),
            "options": JSONValue(["responsive": JSONValue(true), "animation": JSONValue(false)])]);
    }
}
unittest {
    auto c = ChartConfig(ChartKind.bar, ["A", "B"], [ChartSeries("Count", [1.0, 2.0], ["#206bc4"])]);
    auto j = c.toJson();
    assert(j["type"].str == "bar");
    assert(j["data"]["datasets"].array.length == 1);
    c.series[0].values = [1.0];
    bool rejected;
    try { c.toJson(); } catch (Exception) { rejected = true; }
    assert(rejected);
}

/// Numeric coordinates for scatter charts.
struct ChartPoint { double x; double y; }
/// Numeric coordinates and nonnegative pixel radius for bubble charts.
struct BubblePoint { double x; double y; double r; }
struct ScatterSeries { string label; ChartPoint[] points; string color; }
struct BubbleSeries { string label; BubblePoint[] points; string color; }

private JSONValue pointChart(string kind, S)(const(S)[] series) {
    if (!series.length) throw new Exception("Chart series required");
    JSONValue[] datasets;
    foreach (ref const s; series) {
        if (!s.points.length) throw new Exception("Chart points required");
        JSONValue[] data;
        foreach (p; s.points) {
            if (!isFinite(p.x) || !isFinite(p.y))
                throw new Exception("Non-finite chart coordinate");
            JSONValue[string] point = ["x": JSONValue(p.x), "y": JSONValue(p.y)];
            static if (kind == "bubble") {
                if (!isFinite(p.r) || p.r < 0)
                    throw new Exception("Invalid bubble radius");
                point["r"] = JSONValue(p.r);
            }
            data ~= JSONValue(point);
        }
        JSONValue[string] item = ["label": JSONValue(s.label), "data": JSONValue(data)];
        if (s.color.length) item["backgroundColor"] = JSONValue(s.color);
        datasets ~= JSONValue(item);
    }
    return JSONValue(["type": JSONValue(kind),
        "data": JSONValue(["datasets": JSONValue(datasets)]),
        "options": JSONValue(["responsive": JSONValue(true), "animation": JSONValue(false)])]);
}

JSONValue scatterChart(const(ScatterSeries)[] series) {
    return pointChart!("scatter", ScatterSeries)(series);
}
JSONValue bubbleChart(const(BubbleSeries)[] series) {
    return pointChart!("bubble", BubbleSeries)(series);
}

/// Mixed line/bar charts share one categorical axis.
struct MixedSeries { ChartKind kind; ChartSeries series; }
JSONValue mixedChart(string[] labels, const(MixedSeries)[] series) {
    if (!series.length) throw new Exception("Mixed chart series required");
    JSONValue[] datasets;
    foreach (ref const s; series) {
        if (s.kind != ChartKind.line && s.kind != ChartKind.bar)
            throw new Exception("Mixed charts support line and bar datasets only");
        auto config = ChartConfig(s.kind, labels,
            [ChartSeries(s.series.label, s.series.values.dup, s.series.colors.dup)]);
        auto item = config.toJson()["data"]["datasets"].array[0];
        item["type"] = JSONValue(s.kind.to!string);
        datasets ~= item;
    }
    return JSONValue(["type": JSONValue("bar"),
        "data": JSONValue(["labels": JSONValue(labels), "datasets": JSONValue(datasets)]),
        "options": JSONValue(["responsive": JSONValue(true), "animation": JSONValue(false)])]);
}

unittest {
    import std.exception : assertThrown;
    auto s = scatterChart([ScatterSeries("A", [ChartPoint(1, 2)], "#206bc4")]);
    assert(s["type"].str == "scatter");
    assert(s["data"]["datasets"].array[0]["data"].array[0]["x"].floating == 1);
    auto b = bubbleChart([BubbleSeries("A", [BubblePoint(1, 2, 3)], "#206bc4")]);
    assert(b["type"].str == "bubble");
    assertThrown(bubbleChart([BubbleSeries("A", [BubblePoint(1, 2, -1)], "")]));
    assertThrown(scatterChart([ScatterSeries("A", [ChartPoint(double.nan, 2)], "")]));
    auto m = mixedChart(["A"], [
        MixedSeries(ChartKind.bar, ChartSeries("Actual", [2.0], [])),
        MixedSeries(ChartKind.line, ChartSeries("Plan", [3.0], []))]);
    assert(m["data"]["datasets"].array[1]["type"].str == "line");
    assertThrown(mixedChart(["A"], [MixedSeries(ChartKind.pie, ChartSeries("A", [1.0], []))]));
}
