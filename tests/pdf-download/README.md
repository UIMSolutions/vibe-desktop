# Protected local PDF download integration

This test uses the real vendored WebView, WebKitGTK and GTK save chooser,
with a private loopback HTTP fixture and a genuine X11 pointer event via
xdotool. It does not expose a test hook in the application or bypass the
production navigation/download policies.

The Python runner creates a separate temporary HOME, default Downloads
directory and selected destination for each case. The five scenarios are:

- default deny (no opt-in);
- wrong MIME metadata;
- native chooser cancellation;
- successful selection of a new local PDF (exact byte comparison);
- existing destination (sentinel bytes must survive unchanged).

The browser click is independently observed at the local HTTP fixture.
The runner also rejects an unexpected file in the default Downloads
directory. GTK chooser responses are driven by the C++ test only. CI needs
WebKitGTK 4.1 (runtime >= 2.40), GTK3, Xvfb, xdotool, DUB and the native
archive built by DUB. See the Linux CI step for the compile/run command.

The test deliberately uses synthetic document bytes and isolated paths.
It covers the native download flow, not placement/rendering in the full
Document Viewer. The latter remains independently testable.
