# vibe-webview 0.5.0 (development prototype)
DUB library targeting vibe.d >= 0.10.7 and the webview C ABI 0.12.0.

## Build (Linux first)

Install DUB, DMD or LDC, and the native development tools. On Debian/Ubuntu:

    sudo apt install g++ git python3 util-linux pkg-config libgtk-3-dev libwebkit2gtk-4.1-dev libssl-dev zlib1g-dev

    dub test --compiler=dmd
    dub test --compiler=ldc2

The Linux DUB pre-generation hook fetches Webview 0.12.0 into
.dub/native-linux/webview on the first build, applies the guarded GTK sizing
fix and compiles Webview, navigation and clipboard into
.dub/native-linux/libvibe_webview_native.a. Subsequent builds reuse the archive
when the sources and toolchain are unchanged. No system-installed libwebview,
LIBRARY_PATH or LD_LIBRARY_PATH is needed. GTK/WebKitGTK remain system
dependencies. Initial dependency resolution requires internet access; the
native build can reuse a previously downloaded checkout offline.
Linux native compilation currently targets the host architecture.
Windows/macOS retain the external Webview linking path and are unverified.

    cd examples/hello
    dub run --compiler=ldc2

## Architecture
GUI runs on process main thread. HTTP server runs on a dedicated D thread with
its own vibe event loop. Startup semaphore prevents navigation before listen;
atomic stop flag and periodic timer request shutdown on the backend thread.
The JSON bridge runs synchronously on the GUI thread: only short operations.
Use same-origin REST/WebSocket for backend work. Async handlers can be registered via `view.bindAsync(name, &handler)` inside the runDesktop configure callback. Handlers are plain D function pointers taking and returning JSONValue. The bounded mailbox holds up to 256 queued requests; the backend polls every 20 ms and resolves JavaScript promises using webview_return. Handlers must finish cooperatively; blocking handlers can delay shutdown. Managed generic GUI dispatch remains future work. Pending requests are discarded when the window closes. Native handle destruction occurs after backend join.

## Security and limitations
Development prototype only. Loopback is not authentication. Before deployment,
implement per-session authentication, Host/Origin checks, CSRF protection,
trusted navigation restrictions, and authenticated WebSocket upgrades. Never
navigate untrusted pages while native bindings are active. Fixed port is an
example, choose an unused port. Do not share thread-local application objects
between GUI and backend. Runtime backend failure propagation and bounded shutdown
are not implemented. WebSocket support is provided by vibe.d, not demonstrated.
Linux CI verified 0.2.0 with the patched native library. The new 0.3.0 API requires its own CI verification. Compatibility is a target, not a certification.

## DesktopApplication (0.3.0)

```d
import vibe.webview;
import vibe.http.router : URLRouter;

URLRouter createRouter() {
    auto router = new URLRouter;
    router.get("/", (req, res) {
        res.writeBody("<h1>Desktop application</h1>", "text/html");
    });
    return router;
}
void main() {
    DesktopSettings settings;
    settings.title = "My desktop application";
    auto app = new DesktopApplication(settings, &createRouter);
    app.run();
}
```

The factory executes on the backend thread. Bindings and the optional run callback execute on the GUI thread. Settings may also be loaded from a JSON file using DesktopSettings.fromFile. The previous runDesktop API remains available.

**Linux dependency:** The native build hook applies the guarded Webview 0.12.0 GTK sizing correction automatically.

## Examples

See [examples/README.md](examples/README.md) for standalone calculator, protected REST product catalog, native clipboard, manual GUI dispatcher and the original hello example.
