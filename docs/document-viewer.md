# General Document Viewer

Run on Linux: `cd examples/document-viewer && dub run --compiler=ldc2`. Uses the shared PDF viewer build assets. The D module `vibe.webview.document_viewer` exposes documentKind, documentViewerMarkup and documentViewerPage. One viewer per page; register the example adapter and its local dependencies with ResourceRegistry. The file picker reads selected local files in the WebView, not on the server.

PDF: page navigation, zoom, rotation. Raster images (PNG, JPEG, WebP, GIF, BMP): static preview, zoom and rotation, subject to WebKit decoding support. UTF-8 text, Markdown, CSV, JSON, XML, HTML and logs: inert source text, never executable markup. SVG and office documents are deliberately unsupported. Files are limited to 50 MiB, text to 2 MiB, rendered canvas to 16 million pixels. Image decoding occurs before the dimension check; hostile files can still exhaust resources. No network upload, no arbitrary backend filesystem access, no changes to inherited CSP. Runtime validation, format-specific rendering, search, multi-instance support and programmatic document loading remain future work.

The branch depends on the PDF viewer changes in PR #38. Merge the dependency only after successful validation, then rebase or retarget this PR and validate again.
