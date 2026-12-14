module vibe.webview.clipboard;

public import vibe.webview.services;
import core.thread : Thread;
import std.string : fromStringz, toStringz;
import vibe.webview.native;

version (linux) {
    private final class GtkClipboardBackend : IClipboardBackend {
        private Thread owner;
        this() { owner = Thread.getThis(); }
        private void checkOwner() {
            if (Thread.getThis() !is owner)
                throw new Exception("Clipboard requires its GUI owner thread");
        }
        string readText() {
            checkOwner();
            char* value;
            auto status = vibe_webview_clipboard_read(&value);
            scope(exit) if (value) vibe_webview_clipboard_free(value);
            if (status != 0) throw new Exception("Native clipboard read failed");
            return value ? value.fromStringz.idup : "";
        }
        void writeText(string text) {
            checkOwner();
            if (vibe_webview_clipboard_write(text.toStringz, text.length) != 0)
                throw new Exception("Native clipboard write failed");
        }
    }
}

/// Call on the process GUI thread after WebView initialization.
/// All subsequent calls must remain on that thread.
IClipboardService createNativeClipboard(DesktopCapabilities capabilities) {
    version (linux) {
        return new ClipboardService(capabilities, new GtkClipboardBackend);
    } else {
        throw new Exception("Native clipboard backend unavailable on this platform");
    }
}
