module vibe.webview.chartwidgets;
import std.json : JSONValue, JSONType;
import std.string : replace;
import std.exception : enforce;

private string escapeHtml(string s) {
    return s.replace("&", "&amp;").replace("<", "&lt;").replace(">", "&gt;")
        .replace("\"", "&quot;").replace("'", "&#39;");
}
private bool validId(string s) {
    if (!s.length) return false;
    foreach (c; s)
        if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
              (c >= '0' && c <= '9') || c == '-' || c == '_')) return false;
    return true;
}
/// A chart widget with data supplied by the authenticated dashboard endpoint.
struct ChartWidget {
    string id;
    string title;
    JSONValue config;
    bool sparkline;
    void validate() const {
        enforce(validId(id), "Invalid chart widget ID");
        enforce(title.length != 0, "Chart title required");
        enforce(config.type == JSONType.object, "Chart config must be an object");
    }
    string render() const {
        validate();
        return "<canvas id=\"chart-" ~ id ~ "\" role=\"img\" aria-label=\"" ~
            escapeHtml(title) ~ "\"></canvas>";
    }
}
/// Tabler card containing a chart canvas.
struct ChartCard {
    ChartWidget widget;
    string render() const {
        return "<div class=\"col-md-6\"><section class=\"card\"><div class=\"card-header\">" ~
            "<h2 class=\"card-title\">" ~ escapeHtml(widget.title) ~ "</h2></div>" ~
            "<div class=\"card-body\">" ~ widget.render() ~ "</div></section></div>";
    }
}
struct ChartDashboard {
    ChartCard[] cards;
    private void validate() const {
        bool[string] seen;
        foreach (ref const card; cards) {
            card.widget.validate();
            enforce(!(card.widget.id in seen), "Duplicate chart widget ID");
            seen[card.widget.id] = true;
        }
    }
    string render() const {
        validate();
        string result = "<div class=\"row g-3\">";
        foreach (ref const card; cards) result ~= card.render();
        return result ~ "</div>";
    }
    JSONValue toJson() {
        validate();
        JSONValue[] items;
        foreach (ref card; cards) {
            auto w = card.widget;
            items ~= JSONValue(["id": JSONValue(w.id), "title": JSONValue(w.title),
                "config": w.config, "sparkline": JSONValue(w.sparkline)]);
        }
        return JSONValue(items);
    }
}
unittest {
    import std.exception : assertThrown;
    import std.string : indexOf;
    auto c = ChartCard(ChartWidget("sales", "<Sales>", JSONValue(["type": JSONValue("bar")])));
    auto dashboard = ChartDashboard([c]);
    assert(dashboard.render().indexOf("&lt;Sales&gt;") >= 0);
    assert(dashboard.toJson().array[0]["id"].str == "sales");
    dashboard.cards ~= c;
    assertThrown(dashboard.render());
    c.widget.id = "\" onclick=\"bad";
    assertThrown(c.render());
}
