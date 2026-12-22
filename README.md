# vibe-webview 0.5.0 (Linux release candidate)
DUB library targeting vibe.d >= 0.10.7 and the webview C ABI 0.12.0.

## Vibe Desktop namespace migration

New applications can use `import vibe.desktop;` and the corresponding public submodules. The DUB package remains `vibe-webview` during this compatibility stage. See [migration guide](docs/desktop-migration.md).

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
Use same-origin REST/WebSocket for backend work. Async handlers can be registered via `view.bindAsync(name, &handler)` inside the runDesktop configure callback. Handlers are plain D function pointers taking and returning JSONValue. By default, the fixed-size FIFO mailbox holds up to 256 queued requests. The backend polls every 20 ms, drains at most 16 jobs per tick without overlapping batches, and resolves JavaScript promises using webview_return. The active batch is counted separately from queue capacity. This is a work-count limit, not a time deadline. Handlers must finish cooperatively; blocking handlers can delay shutdown. For shutdown-aware work, register `bindCancellableAsync` on DesktopApplication or WebView. The function receives a `BackendCancellationToken` with `isCancellationRequested`, which becomes true when the GUI loop ends and before the backend thread is joined. Pending jobs are discarded and completed responses are not sent after cancellation has been observed. This is application-wide shutdown cancellation, not individual JavaScript promise cancellation. A bounded manual GUI dispatcher is available; automatic scheduling and result futures remain future work. Pending requests are discarded when the window closes. Unexpected backend event-loop exit or an exception escaping the backend loop closes the request mailbox and requests GUI termination via native dispatch. After joining the worker, the caller receives a D exception. If native dispatch fails, the user may need to close the window manually; this is not a hard shutdown timeout. Native handle destruction occurs after backend join. `DesktopApplication` owns its WebView and event loop: callbacks must use `terminate()` to request exit, not `close()` or `run()`. Standalone WebViews may be closed after their event loop has returned; subsequent operations fail with an exception and repeated `close()` is harmless.

## Security and limitations

DesktopApplication defaults to protected mode on Linux: per-session token,
Host/Origin checks, restrictive CSP, native navigation guard and no native
JavaScript bindings or WebSocket upgrades. See [protected mode](docs/protected-mode.md).
Trusted embedded HTML and compatibility mode do not provide this protection;
never load untrusted pages with native bindings. Protected mode is not an OS
sandbox or a defense against hostile local processes. Authenticated WebSocket
upgrades and bounded shutdown remain open. Backend failure notification is cooperative; exceptions handled internally by the HTTP framework are not fatal loop failures.
Choose an unused loopback port and avoid sharing thread-local objects.

Linux CI run [190](https://github.com/UIMSolutions/vibe-webview/actions/runs/49354947348)
passed DMD and LDC unit tests, downstream builds, all 14 example builds,
Neko domain/SQLite tests and GUI, protected HTTP/browser, clipboard and
dispatcher integration tests. This is not a production security certification;
Windows/macOS and interactive runtime tests for every example remain unverified.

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

The backend scheduling limits can be set via D fields or a JSON settings object
(`DesktopSettings.fromFile` or `DesktopSettings.fromJson`):

```json
{
  "backendQueueCapacity": 256,
  "backendBatchSize": 16,
  "backendPollIntervalMs": 20
}
```

Queue capacity must be 1–4096, batch size 1–256 and no greater than capacity,
and polling interval 5–1000 ms. Invalid settings are rejected before creating
the native window. Existing configurations and the legacy runDesktop helper
retain the defaults. These bounds are not hard execution deadlines.

A shutdown-aware handler can periodically examine the token and release its
own resources before returning:

```d
import vibe.desktop : BackendCancellationToken;
import std.json : JSONValue;

JSONValue processWork(JSONValue args, BackendCancellationToken token) {
    // Check between bounded units of actual application work.
    if (token.isCancellationRequested) return JSONValue(null);
    return args;
}
// app.bindCancellableAsync("processWork", &processWork);
```

This does not interrupt blocking I/O or enforce a deadline; the handler must
use bounded operations and poll the signal cooperatively. Existing bindAsync
handlers are unchanged. Both binding forms remain unavailable in protected mode.

The factory executes on the backend thread. In compatibility mode, bindings and the optional run callback execute on the GUI thread. Settings may also be loaded from a JSON file using DesktopSettings.fromFile. The previous runDesktop API remains available.

**Linux dependency:** The native build hook applies the guarded Webview 0.12.0 GTK sizing correction automatically.

## Examples

See [examples/README.md](examples/README.md) for the complete 14-example catalog, including [Neko Desktop](examples/neko-desktop/README.md). See [CHANGELOG.md](CHANGELOG.md) for release changes.
