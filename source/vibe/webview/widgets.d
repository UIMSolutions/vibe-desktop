module vibe.webview.widgets;

/// Static, composable Tabler HTML fragments. All external text is escaped.
import std.string : replace;
import std.conv : to;
import std.exception : enforce;

private string escapeHtml(string value) {
    return value.replace("&", "&amp;").replace("<", "&lt;")
        .replace(">", "&gt;").replace("\"", "&quot;").replace("'", "&#39;");
}

enum Tone { primary, secondary, success, danger, warning, info }

struct Widget {
    private string markup;
    string render() const { return markup; }
}

private string childrenHtml(const(Widget)[] children) {
    string result;
    foreach (child; children) result ~= child.render();
    return result;
}

Widget textWidget(string value) {
    return Widget("<p>" ~ escapeHtml(value) ~ "</p>");
}

Widget button(string label, Tone tone = Tone.primary, bool disabled = false) {
    return Widget("<button type=\"button\" class=\"btn btn-" ~ tone.to!string
        ~ "\"" ~ (disabled ? " disabled" : "") ~ ">" ~ escapeHtml(label) ~ "</button>");
}

Widget badge(string label, Tone tone = Tone.secondary) {
    return Widget("<span class=\"badge bg-" ~ tone.to!string ~ "-lt\">"
        ~ escapeHtml(label) ~ "</span>");
}

Widget alert(string message, Tone tone = Tone.info) {
    return Widget("<div role=\"alert\" class=\"alert alert-" ~ tone.to!string
        ~ "\">" ~ escapeHtml(message) ~ "</div>");
}

Widget card(string title, Widget[] children...) {
    return Widget("<section class=\"card\"><div class=\"card-header\"><h2 class=\"card-title\">"
        ~ escapeHtml(title) ~ "</h2></div><div class=\"card-body\">"
        ~ childrenHtml(children) ~ "</div></section>");
}

Widget stack(Widget[] children...) {
    return Widget("<div class=\"d-flex flex-column gap-3\">" ~ childrenHtml(children) ~ "</div>");
}

Widget metric(string label, string value) {
    return card(label, Widget("<div class=\"h1 mb-0\">" ~ escapeHtml(value) ~ "</div>"));
}

Widget progress(uint percent, string label) {
    enforce(percent <= 100, "Progress must be between 0 and 100");
    auto n = percent.to!string;
    return Widget("<label class=\"form-label\">" ~ escapeHtml(label)
        ~ "<progress class=\"w-100\" max=\"100\" value=\"" ~ n
        ~ "\">" ~ n ~ "%</progress></label>");
}

Widget textInput(string label, string name, string value = "") {
    return Widget("<label class=\"form-label\">" ~ escapeHtml(label)
        ~ "<input type=\"text\" class=\"form-control\" name=\"" ~ escapeHtml(name)
        ~ "\" value=\"" ~ escapeHtml(value) ~ "\"></label>");
}

Widget table(string[] headers, string[][] rows) {
    enforce(headers.length > 0, "Table requires headers");
    string html = "<div class=\"table-responsive\"><table class=\"table table-vcenter\"><thead><tr>";
    foreach (header; headers) html ~= "<th scope=\"col\">" ~ escapeHtml(header) ~ "</th>";
    html ~= "</tr></thead><tbody>";
    foreach (row; rows) {
        enforce(row.length == headers.length, "Table row width mismatch");
        html ~= "<tr>";
        foreach (cell; row) html ~= "<td>" ~ escapeHtml(cell) ~ "</td>";
        html ~= "</tr>";
    }
    return Widget(html ~ "</tbody></table></div>");
}

/// Serve via ResourceRegistry; the CSS is supplied by the existing embedded asset pipeline.
string widgetPage(string title, Widget body) {
    return "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\">"
        ~ "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">"
        ~ "<title>" ~ escapeHtml(title) ~ "</title><link rel=\"stylesheet\" href=\"/style.css\">"
        ~ "</head><body><main class=\"container-xl py-4\"><h1>" ~ escapeHtml(title)
        ~ "</h1>" ~ body.render() ~ "</main></body></html>";
}

unittest {
    import std.algorithm.searching : canFind;
    import std.exception : assertThrown;
    assert(textWidget("<script>&").render() == "<p>&lt;script&gt;&amp;</p>");
    assert(button("Save", Tone.primary, true).render().canFind(" disabled"));
    assert(textInput("Name", "x\" onclick=\"bad").render().canFind("&quot;"));
    assert(card("Title", badge("OK")).render().canFind("badge bg-secondary-lt"));
    assert(widgetPage("<Title>", stack(metric("Products", "128"), progress(50, "Ready"))).canFind("&lt;Title&gt;"));
    assert(table(["Name"], [["<unsafe>"]]).render().canFind("&lt;unsafe&gt;"));
    assertThrown(table(["Name"], [["one", "two"]]));
    assertThrown(progress(101, "Invalid"));
}
