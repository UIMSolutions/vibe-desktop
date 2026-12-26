# Protected vector viewer integration

Runs the actual Document Viewer markup, assets, PDF.js worker, capture widget
and vector exporter in a protected native WebKitGTK window with Xvfb.
The fixture creates a two-page synthetic PDF locally, opens it with the
viewer file-change event, checks its SHA-256, navigates to page 2, captures
a synthetic pointer stroke, places it, prepares a vector copy, reopens
that exact output in PDF.js and checks both text pages. Closing the document
must revoke the prepared download and discard the mark.

The test-only script simulates file selection and pointer input; pointer
capture is shimmed on the fixture canvas because synthetic events cannot
acquire OS capture. It intercepts the generated output Blob at creation
without relaxing the production CSP or making a new file-write endpoint.
It does not click the native save dialog; the separate protected native PDF
download suite covers actual consent, cancellation and byte-exact saving.

Run via `python3 tests/vector-viewer/test_runner.py` with the native Linux
toolchain, npm build dependencies, Xvfb and dbus-run-session.
