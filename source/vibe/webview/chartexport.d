module vibe.webview.chartexport;

import std.json : JSONValue, JSONType;
import std.string : replace, strip;
import std.exception : enforce;

/// Long-form CSV, one row per data point. Text cells are protected against
/// spreadsheet formula interpretation; numeric cells remain numeric.
string chartCsv(JSONValue config) {
    auto data = config["data"];
    string result = "series,label,x,y,r\r\n";
    foreach (dataset; data["datasets"].array) {
        auto name = dataset["label"].str;
        foreach (i, point; dataset["data"].array) {
            string label;
            if ("labels" in data.object) {
                auto labels = data["labels"].array;
                enforce(i < labels.length, "Missing chart label");
                label = labels[i].str;
            }
            result ~= csvText(name) ~ "," ~ csvText(label) ~ ",";
            if (point.type == JSONType.object) {
                result ~= numeric(point["x"]) ~ "," ~ numeric(point["y"]) ~ ",";
                if ("r" in point.object) result ~= numeric(point["r"]);
            } else {
                result ~= "," ~ numeric(point) ~ ",";
            }
            result ~= "\r\n";
        }
    }
    return result;
}

private string numeric(JSONValue value) {
    switch (value.type) {
        case JSONType.integer:
        case JSONType.uinteger:
        case JSONType.float_:
            return value.toString();
        default: throw new Exception("Numeric chart value required");
    }
}
private string csvText(string value) {
    auto trimmed = value.strip();
    if (value.length && (value[0] == '\t' || value[0] == '\r' || value[0] == '\n' ||
        (trimmed.length && (trimmed[0] == '=' || trimmed[0] == '+' ||
        trimmed[0] == '-' || trimmed[0] == '@'))))
        value = "'" ~ value;
    return "\"" ~ value.replace("\"", "\"\"") ~ "\"";
}

unittest {
    import vibe.webview.chartjs;
    import std.string : indexOf;
    auto c = ChartConfig(ChartKind.bar, ["=1+1"],
        [ChartSeries("A,\"B", [-2.0], [])]).toJson();
    auto csv = chartCsv(c);
    assert(csv.indexOf("\"A,\"\"B\",\"'=1+1\",,-2") >= 0);
    auto point = bubbleChart([BubbleSeries("A", [BubblePoint(1, 2, 3)], "")]);
    auto expected = "\"A\",\"\"," ~ JSONValue(1.0).toString() ~ "," ~
        JSONValue(2.0).toString() ~ "," ~ JSONValue(3.0).toString() ~ "\r\n";
    assert(chartCsv(point).indexOf(expected) >= 0);
}
