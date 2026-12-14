module app;
import vibe.webview : WebView;
import std.json : JSONValue;
import std.file : exists, readText, write;
void main() {
    auto view = new WebView;
    scope(exit) view.close();
    view.title("Offline workspace");
    view.size(900,600);
    enum path = "workspace.txt";
    view.bind("loadDraft", (JSONValue args) => JSONValue(exists(path) ? readText(path) : ""));
    view.bind("saveDraft", (JSONValue args) {
        auto values = args.array;
        if (values.length != 1 || values[0].str.length > 65536) throw new Exception("Invalid draft");
        write(path,values[0].str);
        return JSONValue(true);
    });
    view.html(import("index.html"));
    view.run();
}
