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
A real GTK clipboard adapter, GUI-thread dispatch and platform integration
tests are still required. Dialog, notification and window capability names
are reserved; their services are not implemented yet. File selection will
not imply arbitrary filesystem access. Windows and macOS remain unverified.
