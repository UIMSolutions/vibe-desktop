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
Cross-thread GUI dispatch is still required. Dialog, notification and window capability names
are reserved; their services are not implemented yet. File selection will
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
