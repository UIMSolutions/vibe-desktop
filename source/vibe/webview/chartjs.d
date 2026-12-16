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
