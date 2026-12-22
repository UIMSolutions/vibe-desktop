# Desktop Capability Model (0.5.0 development)

The capability policy defaults to deny. Trusted D code constructs a policy
using DesktopCapabilities.grant and passes it by value to service facades.
Read and write privileges are independent. Unknown and combined enum values
are rejected. This is application-level policy, not OS-level sandboxing.

Example (requires an application-provided IClipboardBackend):

    import vibe.webview.services;

    auto policy = DesktopCapabilities.grant(DesktopCapability.clipboardWrite);
    auto clipboard = new ClipboardService(policy, backend);
    clipboard.writeText("Hello");

The backend interface is for trusted platform adapters only; never give an
untrusted caller direct access to it. Native adapters must execute on their
owning GUI thread. No clipboard access is exported to JavaScript or HTTP.
Protected mode continues to prohibit native JavaScript bindings.

The clipboard facade and deny-before-dispatch unit tests are implemented.
A GTK clipboard adapter and integration test now exist; CI verification is pending.
Cross-thread GUI dispatch is still required. Open-file dialog, notification and window capability names
are reserved; their general services are not implemented yet. A narrow PDF save policy is described below. File selection will
not imply arbitrary filesystem access. Windows and macOS remain unverified.

## Native clipboard on Linux

After creating a WebView on the process GUI thread, import
vibe.webview.clipboard and call createNativeClipboard(policy). The returned
service must be used only on that thread, while GTK is alive. Calls from
other threads fail rather than scheduling work. The native read is synchronous
and may block while waiting for the clipboard owner. No text available maps
to an empty string. Text is UTF-8; embedded NUL is rejected. Compile
native/linux/clipboard.cpp into the custom libwebview.so as shown in CI.
The protected browser has no clipboard bridge supplied by this service.

## GUI dispatcher foundation

GuiDispatcher is a bounded, mutex-protected queue for trusted D jobs.
Construct it on the GUI thread. Worker threads may post delegates; only
that owner may pump or close the queue. post returns false on overflow or
shutdown. pump executes a bounded batch, optionally reporting exceptions.
close discards pending jobs; running jobs are not interrupted. Captured
state must be immutable or explicitly synchronized. Do not block a vibe.d
fiber waiting for a GUI job. This initial dispatcher requires an explicit
owner-side pump: automatic Webview event-loop scheduling and async result
futures are not yet integrated. It is not exposed to browser code.

## Opt-in protected PDF downloads (Linux)

Trusted application code may call
`DesktopApplication.enableLocalPdfDownloads(DesktopCapabilities.grant(DesktopCapability.saveFileDialog))`
before running a protected application. There is no opt-in in the default
settings, no general filesystem or download API, and no new HTTP or JS
binding. The protected WebKit context rejects downloads without an associated
view and downloads initiated by its guarded view unless explicitly enabled
and matching that view's exact loopback Blob origin. Other associated views
are not modified. A user-gesture Blob navigation, if encountered, is
converted to a download, never displayed as a page. An HTML download event
may bypass navigation policy, but it still requires native file selection.

Only a PDF MIME response with a declared nonzero length up to 64 MiB is
eligible. MIME metadata does not validate the contents. At most one download
per protected view can be active; a GTK modal save chooser must accept a new
local .pdf destination. WebKit overwrite permission is disabled. User
cancellation, unsupported responses, and closing the browser cancel the
transfer; an interrupted transfer can leave a partial file. This is not a
general-purpose file dialog service. WebKitGTK 2.40+ is required for opt-in
asynchronous destination handling. A WebKitGTK/Xvfb integration suite covers the native save path, default deny,
wrong MIME, cancellation and existing destinations. It must pass Linux CI
before this feature is considered validated.
