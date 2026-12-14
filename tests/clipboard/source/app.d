module app;
import vibe.webview : WebView;
import vibe.webview.clipboard;
import std.exception : assertThrown;
import std.stdio : writeln;
import core.thread : Thread;

void main() {
    auto view = new WebView;
    scope(exit) view.close();
    auto service = createNativeClipboard(DesktopCapabilities.grant(
        DesktopCapability.clipboardRead, DesktopCapability.clipboardWrite));
    auto denied = createNativeClipboard(DesktopCapabilities.init);
    assertThrown!CapabilityDenied(denied.readText());
    assertThrown!CapabilityDenied(denied.writeText("denied"));
    service.writeText("Grüße aus D – 日本語");
    assert(service.readText() == "Grüße aus D – 日本語");
    auto writer = createNativeClipboard(DesktopCapabilities.grant(
        DesktopCapability.clipboardWrite));
    assertThrown!CapabilityDenied(writer.readText());
    assertThrown(service.writeText("bad\0text"));
    bool rejected;
    auto worker = new Thread({
        try { service.readText(); }
        catch (Exception) { rejected = true; }
    });
    worker.start();
    worker.join();
    assert(rejected);
    writeln("Native clipboard integration passed");
}
