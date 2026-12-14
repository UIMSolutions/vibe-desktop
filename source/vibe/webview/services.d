module vibe.webview.services;

public import vibe.webview.capabilities;

/// Platform adapters must execute on their owning GUI thread.
interface IClipboardBackend {
    string readText();
    void writeText(string text);
}

interface IClipboardService {
    string readText();
    void writeText(string text);
}

/// Trusted D callers only. No JavaScript exposure is provided.
final class ClipboardService : IClipboardService {
    private DesktopCapabilities policy;
    private IClipboardBackend backend;

    this(DesktopCapabilities policy, IClipboardBackend backend) {
        if (backend is null) throw new Exception("Clipboard backend required");
        this.policy = policy;
        this.backend = backend;
    }

    string readText() {
        policy.require(DesktopCapability.clipboardRead);
        return backend.readText();
    }

    void writeText(string text) {
        policy.require(DesktopCapability.clipboardWrite);
        backend.writeText(text);
    }
}

unittest {
    import std.exception : assertThrown;
    static final class Fake : IClipboardBackend {
        string value = "original";
        uint reads, writes;
        string readText() { ++reads; return value; }
        void writeText(string text) { ++writes; value = text; }
    }
    auto backend = new Fake;
    auto denied = new ClipboardService(DesktopCapabilities.init, backend);
    assertThrown!CapabilityDenied(denied.readText());
    assertThrown!CapabilityDenied(denied.writeText("blocked"));
    assert(backend.reads == 0 && backend.writes == 0);
    auto writer = new ClipboardService(
        DesktopCapabilities.grant(DesktopCapability.clipboardWrite), backend);
    writer.writeText("updated");
    assertThrown!CapabilityDenied(writer.readText());
    auto reader = new ClipboardService(
        DesktopCapabilities.grant(DesktopCapability.clipboardRead), backend);
    assert(reader.readText() == "updated");
    assertThrown!CapabilityDenied(reader.writeText("blocked"));
    assert(backend.reads == 1 && backend.writes == 1);
}
