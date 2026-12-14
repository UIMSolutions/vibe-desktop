module app;
import vibe.webview : WebView;
import vibe.webview.clipboard;
import vibe.webview.dispatcher;
import core.thread : Thread;
import std.exception : assertThrown;
import std.stdio : writeln;

void main() {
    auto view = new WebView;
    scope(exit) view.close();
    auto dispatcher = new GuiDispatcher(2);
    scope(exit) dispatcher.close();
    auto clipboard = createNativeClipboard(DesktopCapabilities.grant(
        DesktopCapability.clipboardRead, DesktopCapability.clipboardWrite));
    bool completed;
    bool accepted;
    bool rejected;
    auto worker = new Thread({
        try { dispatcher.pump(); }
        catch (Exception) { rejected = true; }
        accepted = dispatcher.post({
            clipboard.writeText("GUI dispatch");
            assert(clipboard.readText() == "GUI dispatch");
            completed = true;
        });
    });
    worker.start();
    worker.join();
    assert(accepted && rejected && !completed);
    assert(dispatcher.pump() == 1 && completed);
    dispatcher.close();
    assert(!dispatcher.post({}));
    writeln("GUI dispatcher integration passed");
}
