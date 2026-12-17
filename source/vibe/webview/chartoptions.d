module vibe.webview.chartoptions;

import std.json : JSONValue, JSONType, parseJSON;
import std.exception : enforce;
import std.math : isFinite;

enum ChartOrientation { vertical, horizontal }

/// Cartesian options for line/bar charts. Secondary axis is vertical only.
struct CartesianOptions {
    ChartOrientation orientation;
    bool stacked;
    bool secondaryAxis;
    bool showLegend = true;
    string xTitle;
    string yTitle;
    string secondaryTitle;
    size_t[] secondaryDatasets;

    JSONValue apply(JSONValue source) const {
        // Copy to avoid mutating caller-owned associative arrays.
        auto result = parseJSON(source.toString());
        enforce(result.type == JSONType.object, "Chart object required");
        auto kind = result["type"].str;
        enforce(kind == "line" || kind == "bar", "Cartesian line/bar chart required");
        enforce(orientation == ChartOrientation.vertical || !secondaryAxis,
            "Secondary axis requires vertical orientation");
        enforce(secondaryAxis || !secondaryDatasets.length, "Secondary axis is disabled");
        enforce(!(stacked && secondaryAxis), "Stacking with secondary axis is unsupported");
        auto data = result["data"];
        auto datasets = data["datasets"].array;
        foreach (ref dataset; datasets) {
            if ("type" in dataset.object) {
                auto datasetKind = dataset["type"].str;
                enforce(datasetKind == "line" || datasetKind == "bar", "Unsupported dataset");
            }
        }
        foreach (i; secondaryDatasets) {
            enforce(i < datasets.length, "Secondary dataset index out of bounds");
            datasets[i]["yAxisID"] = JSONValue("y1");
        }
        data["datasets"] = JSONValue(datasets);
        result["data"] = data;

        JSONValue[string] options;
        if ("options" in result.object) options = result["options"].object;
        options["indexAxis"] = JSONValue(orientation == ChartOrientation.horizontal ? "y" : "x");
        JSONValue[string] scales;
        scales["x"] = axis(xTitle, stacked);
        scales["y"] = axis(yTitle, stacked);
        if (secondaryAxis) {
            auto second = axis(secondaryTitle, false);
            second["position"] = JSONValue("right");
            second["grid"] = JSONValue(["drawOnChartArea": JSONValue(false)]);
            scales["y1"] = second;
        }
        options["scales"] = JSONValue(scales);
        JSONValue[string] plugins;
        if ("plugins" in options) plugins = options["plugins"].object;
        plugins["legend"] = JSONValue(["display": JSONValue(showLegend)]);
        options["plugins"] = JSONValue(plugins);
        result["options"] = JSONValue(options);
        return result;
    }
}

private JSONValue axis(string title, bool stacked) {
    return JSONValue(["stacked": JSONValue(stacked),
        "title": JSONValue(["display": JSONValue(title.length != 0), "text": JSONValue(title)])]);
}

unittest {
    import vibe.webview.chartjs;
    import std.exception : assertThrown;
    auto chart = ChartConfig(ChartKind.bar, ["A"],
        [ChartSeries("Actual", [2.0], []), ChartSeries("Cost", [3.0], [])]).toJson();
    CartesianOptions opts;
    opts.orientation = ChartOrientation.horizontal;
    opts.stacked = true;
    auto h = opts.apply(chart);
    assert(h["options"]["indexAxis"].str == "y");
    assert(h["options"]["scales"]["x"]["stacked"].type == JSONType.true_);
    opts.orientation = ChartOrientation.vertical;
    opts.stacked = false;
    opts.secondaryAxis = true;
    opts.secondaryDatasets = [1];
    auto dual = opts.apply(chart);
    assert(dual["data"]["datasets"].array[1]["yAxisID"].str == "y1");
    assert(!("yAxisID" in chart["data"]["datasets"].array[1].object));
    opts.secondaryDatasets = [2];
    assertThrown(opts.apply(chart));
}
