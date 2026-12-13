import vibe.webview;
import vibe.vibe;
import std.json : JSONValue;

void main() {
    runDesktop("Hello vibe-webview", 18765, (req, res) {
        if (req.path == "/api/hello") {
            res.writeBody(`{"message":"Hallo von vibe.d"}`, "application/json");
        } else if (req.path == "/") {
            res.writeBody(`<!doctype html><meta charset="utf-8"><h1>vibe-webview</h1>
<button onclick="fetch('/api/hello').then(r=>r.json()).then(x=>out.textContent=x.message)">REST</button>
<button onclick="nativeHello().then(x=>out.textContent=x)">Native bridge</button><p id="out"></p>`, "text/html; charset=utf-8");
        } else { res.statusCode = 404; res.writeBody("Not found", "text/plain"); }
    }, (view) {
        view.bind("nativeHello", (args) => JSONValue("Hallo aus D"));
    });
}
