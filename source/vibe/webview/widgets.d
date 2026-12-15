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
string widgetPage(string title, Widget body, bool events = false) {
    return "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\">"
        ~ "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">"
        ~ "<title>" ~ escapeHtml(title) ~ "</title><link rel=\"stylesheet\" href=\"/style.css\">"
        ~ (events ? "<script src=\"/app.js\" defer></script>" : "")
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

Widget eventButton(string label, string action, Tone tone = Tone.primary) {
    enforce(action.length > 0, "Action required");
    foreach (c; action)
        enforce((c >= 'a' && c <= 'z') || (c >= '0' && c <= '9') || c == '-', "Invalid action");
    return Widget("<button type=\"button\" class=\"btn btn-" ~ tone.to!string
        ~ "\" data-widget-action=\"" ~ action ~ "\">" ~ escapeHtml(label) ~ "</button>");
}

Widget eventStatus(string message = "") {
    return Widget("<p role=\"status\" id=\"widget-status\">" ~ escapeHtml(message) ~ "</p>");
}

/// Optional event adapter. Serve as /app.js, never inline.
enum widgetEventScript = q"JS
(() => {
    'use strict';
    const token = location.hash.slice(1);
    history.replaceState(null, '', location.pathname + location.search);
    document.addEventListener('click', async (event) => {
        const button = event.target.closest('button[data-widget-action]');
        if (!button || button.disabled) return;
        const status = document.getElementById('widget-status');
        const form = button.closest('[data-widget-form]');
        const data = Object.create(null);
        if (form) {
            for (const field of form.querySelectorAll('input[name], select[name], textarea[name]')) {
                if (field.disabled) continue;
                if (!field.reportValidity()) return;
                if (field.type === 'radio' && !field.checked) continue;
                if (Object.hasOwn(data, field.name)) {
                    if (status) status.textContent = 'Duplicate field name';
                    return;
                }
                data[field.name] = field.type === 'checkbox' ? field.checked : field.value;
            }
        }
        button.disabled = true;
        try {
            const response = await fetch('/api/widgets/action/' + encodeURIComponent(button.dataset.widgetAction), {
                method: 'POST',
                headers: {'X-Desktop-Token': token, 'Content-Type': 'application/json'},
                body: JSON.stringify(data),
                credentials: 'same-origin'
            });
            if (response.headers.get('Content-Type')?.includes('application/json')) {
                const result = await response.json();
                if (form) {
                    for (const field of form.querySelectorAll('input[name], select[name], textarea[name]')) {
                        field.classList.remove('is-invalid');
                        field.removeAttribute('aria-invalid');
                        const message = result.errors && Object.hasOwn(result.errors, field.name)
                            ? result.errors[field.name] : '';
                        if (typeof message === 'string' && message) {
                            field.classList.add('is-invalid');
                            field.setAttribute('aria-invalid', 'true');
                        }
                    }
                    const messages = form.querySelector('[data-widget-errors]');
                    if (messages) messages.textContent = Object.values(result.errors || {}).join(' · ');
                }
                if (status) status.textContent = typeof result.message === 'string' ? result.message : 'Action failed';
            } else {
                if (!response.ok) throw new Error('Action failed');
                if (status) status.textContent = await response.text();
            }
        } catch {
            if (status) status.textContent = 'Action failed';
        } finally {
            button.disabled = false;
        }
    });
})();
JS";

unittest {
    import std.algorithm.searching : canFind;
    import std.exception : assertThrown;
    assert(eventButton("Save", "save").render().canFind("data-widget-action=\"save\""));
    assertThrown(eventButton("Save", "../save"));
    assert(eventStatus("<unsafe>").render().canFind("&lt;unsafe&gt;"));
}

/** Responsive layout with equal-width columns from the md breakpoint. */
Widget grid(uint columns, Widget[] children...) {
    enforce(columns >= 1 && columns <= 6, "Grid columns must be between 1 and 6");
    string html = "<div class=\"row row-cols-1 row-cols-md-" ~ columns.to!string ~ " g-3\">";
    foreach (child; children) html ~= "<div class=\"col\">" ~ child.render() ~ "</div>";
    return Widget(html ~ "</div>");
}

/// Horizontal arrangement, wrapping on narrow screens.
Widget row(Widget[] children...) {
    return Widget("<div class=\"d-flex flex-wrap align-items-center gap-3\">"
        ~ childrenHtml(children) ~ "</div>");
}

/// Vertical arrangement.
Widget column(Widget[] children...) {
    return stack(children);
}

struct SelectOption {
    string value;
    string label;
}

private string fieldName(string name) {
    enforce(name.length > 0, "Field name required");
    return escapeHtml(name);
}

private Widget inputField(string type, string label, string name, string value,
    bool required, string attributes = "") {
    return Widget("<label class=\"form-label\">" ~ escapeHtml(label)
        ~ "<input class=\"form-control\" type=\"" ~ type ~ "\" name=\"" ~ fieldName(name)
        ~ "\" value=\"" ~ escapeHtml(value) ~ "\"" ~ (required ? " required" : "")
        ~ attributes ~ "></label>");
}

/// Integer number field with optional required constraint.
Widget numberInput(string label, string name, long value = 0, bool required = false) {
    return inputField("number", label, name, value.to!string, required, " step=\"1\"");
}

/// ISO date field (empty or YYYY-MM-DD).
Widget dateInput(string label, string name, string value = "", bool required = false) {
    if (value.length) {
        import std.datetime : Date;
        enforce(value.length == 10 && value[4] == '-' && value[7] == '-', "Invalid date");
        auto parsed = Date.fromISOExtString(value);
        enforce(parsed.toISOExtString() == value, "Invalid date");
    }
    return inputField("date", label, name, value, required);
}

Widget textArea(string label, string name, string value = "", uint rows = 4,
    bool required = false) {
    enforce(rows >= 1 && rows <= 100, "Textarea rows out of range");
    return Widget("<label class=\"form-label\">" ~ escapeHtml(label)
        ~ "<textarea class=\"form-control\" name=\"" ~ fieldName(name)
        ~ "\" rows=\"" ~ rows.to!string ~ "\"" ~ (required ? " required" : "") ~ ">"
        ~ "\n" ~ escapeHtml(value) ~ "</textarea></label>");
}

Widget checkbox(string label, string name, bool checked = false, string value = "true") {
    return Widget("<label class=\"form-check\"><input class=\"form-check-input\" type=\"checkbox\" name=\""
        ~ fieldName(name) ~ "\" value=\"" ~ escapeHtml(value) ~ "\""
        ~ (checked ? " checked" : "") ~ "><span class=\"form-check-label\">"
        ~ escapeHtml(label) ~ "</span></label>");
}

Widget radioButton(string label, string name, string value, bool checked = false) {
    return Widget("<label class=\"form-check\"><input class=\"form-check-input\" type=\"radio\" name=\""
        ~ fieldName(name) ~ "\" value=\"" ~ escapeHtml(value) ~ "\""
        ~ (checked ? " checked" : "") ~ "><span class=\"form-check-label\">"
        ~ escapeHtml(label) ~ "</span></label>");
}

Widget selectInput(string label, string name, SelectOption[] options,
    string selected = "", bool required = false) {
    enforce(options.length > 0, "Select requires options");
    bool[string] seen;
    bool matched;
    string html = "<label class=\"form-label\">" ~ escapeHtml(label)
        ~ "<select class=\"form-select\" name=\"" ~ fieldName(name) ~ "\""
        ~ (required ? " required" : "") ~ ">";
    foreach (option; options) {
        enforce(option.value !in seen, "Duplicate option value");
        seen[option.value] = true;
        bool active = option.value == selected;
        matched |= active;
        html ~= "<option value=\"" ~ escapeHtml(option.value) ~ "\""
            ~ (active ? " selected" : "") ~ ">" ~ escapeHtml(option.label) ~ "</option>";
    }
    enforce(matched || !selected.length, "Unknown selected value");
    return Widget(html ~ "</select></label>");
}

unittest {
    import std.algorithm.searching : canFind;
    import std.exception : assertThrown;
    assert(grid(2, column(textWidget("A")), textWidget("B")).render().canFind("row-cols-md-2"));
    assert(row(button("A"), button("B")).render().canFind("flex-wrap"));
    assertThrown(grid(0, textWidget("A")));
    assert(numberInput("Count", "count", -2, true).render().canFind("value=\"-2\" required"));
    assert(dateInput("Date", "date", "2024-02-29").render().canFind("2024-02-29"));
    assertThrown(dateInput("Date", "date", "bad"));
    assert(textArea("Notes", "notes", "</textarea>").render().canFind("&lt;/textarea&gt;"));
    assertThrown(textArea("Notes", "notes", "", 0));
    assert(checkbox("Active", "active", true).render().canFind(" checked"));
    assert(radioButton("A", "kind", "a", true).render().canFind(" checked"));
    auto options = [SelectOption("a", "Alpha"), SelectOption("b", "<Beta>")];
    assert(selectInput("Kind", "kind", options, "b").render().canFind("value=\"b\" selected>&lt;Beta&gt;"));
    assertThrown(selectInput("Kind", "kind", options, "unknown"));
    assertThrown(selectInput("Kind", "kind", [SelectOption("a", "A"), SelectOption("a", "B")]));
}

/** Scope an action button to named input fields. No native form submission. */
Widget formFields(Widget[] children...) {
    return Widget("<div data-widget-form class=\"d-flex flex-column gap-3\">"
        ~ childrenHtml(children) ~ "</div>");
}

/// Strict scalar decoding for an explicitly declared field schema.
struct FieldValues {
    private import std.json : JSONValue, JSONType, parseJSON;
    private JSONValue data;

    this(string payload) {
        enforce(payload.length <= 65536, "Payload too large");
        data = parseJSON(payload);
        enforce(data.type == JSONType.object, "Expected JSON object");
    }

    private JSONValue field(string name) {
        enforce(name in data.object, "Missing field: " ~ name);
        return data[name];
    }

    string text(string name) {
        auto v = field(name);
        enforce(v.type == JSONType.string, "Expected text");
        return v.str;
    }

    long integer(string name) {
        auto raw = text(name);
        enforce(raw.length > 0, "Expected integer");
        size_t start = raw[0] == '-' ? 1 : 0;
        enforce(start < raw.length, "Expected integer");
        foreach (c; raw[start .. $]) enforce(c >= '0' && c <= '9', "Expected integer");
        return raw.to!long;
    }

    bool boolean(string name) {
        auto v = field(name);
        enforce(v.type == JSONType.true_ || v.type == JSONType.false_, "Expected boolean");
        return v.type == JSONType.true_;
    }

    void requireOnly(string[] names) {
        import std.algorithm.searching : canFind;
        foreach (key; data.object.keys)
            enforce(names.canFind(key), "Unexpected field");
    }
}

unittest {
    import std.algorithm.searching : canFind;
    import std.exception : assertThrown;
    assert(formFields(textInput("Name", "name"), eventButton("Save", "save")).render().canFind("data-widget-form"));
    auto fields = FieldValues(`{"name":"Notebook","quantity":"12","active":true}`);
    fields.requireOnly(["name", "quantity", "active"]);
    assert(fields.text("name") == "Notebook");
    assert(fields.integer("quantity") == 12);
    assert(fields.boolean("active"));
    assertThrown(fields.integer("name"));
    assertThrown(fields.text("missing"));
    assertThrown(fields.requireOnly(["name"]));
    assertThrown(FieldValues("[]"));
}

/** A structured validation response; messages must not contain secrets. */
struct WidgetValidation {
    string message;
    string[string] errors;
    bool valid() const { return errors.length == 0; }

    void reject(string field, string reason) {
        enforce(field.length && reason.length, "Field and message required");
        errors[field] = reason;
    }

    string toJson() const {
        import std.json : JSONValue;
        JSONValue[string] fields;
        foreach (key, value; errors) fields[key] = JSONValue(value);
        return JSONValue(["message": JSONValue(message), "errors": JSONValue(fields),
            "valid": JSONValue(valid())]).toString();
    }
}

Widget formErrors() {
    return Widget("<div data-widget-errors role=\"alert\" class=\"text-danger\"></div>");
}

unittest {
    import std.json : parseJSON;
    import std.algorithm.searching : canFind;
    WidgetValidation result;
    result.message = "Invalid product";
    assert(result.valid());
    result.reject("quantity", "Must be positive");
    assert(!result.valid());
    auto json = parseJSON(result.toJson());
    assert(json["errors"]["quantity"].str == "Must be positive");
    assert(formErrors().render().canFind("role=\"alert\""));
}
