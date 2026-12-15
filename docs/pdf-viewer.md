# Offline PDF viewer

Run the Linux example:
```sh
cd examples/pdf-viewer
dub run --compiler=ldc2
```

Select a local PDF with the file picker. The renderer reads the selected file in the WebView, not through an arbitrary server filesystem path or upload. Previous/next, zoom, rotation and close are supported. The PDF.js legacy module and worker and Tabler CSS are pinned and embedded at build time; npm is needed on first build but not at runtime. PDF.js license is embedded. The worker and module are the only new unauthenticated static paths; PDF document URLs remain protected. CSP and session checks remain in force.

Rendering uses canvas only, with no PDF scripting, annotation action handling or external links. Eval and WASM are disabled; file size is limited to 50 MiB and canvas area to 16 million pixels. These are resource limits, not a guarantee of safe processing of hostile files. Keep the rendering dependency and WebKit updated.

Limitations: initial Linux example, no reusable D widget API yet, no search/text selection, print, password entry, annotations or document management integration. Some PDFs requiring additional fonts, CMaps or WASM codecs may render incompletely. Browser rendering and offline execution require runtime verification; CI builds the example and checks JavaScript syntax.
