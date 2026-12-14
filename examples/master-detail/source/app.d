module app;
import vibe.webview : WebView;
void main() {
    auto view = new WebView;
    scope(exit) view.close();
    view.title("Master detail");
    view.size(1000,650);
    view.html(import("index.html"));
    view.run();
}
