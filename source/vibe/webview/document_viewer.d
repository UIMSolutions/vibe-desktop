module vibe.webview.document_viewer;

import std.path : extension;
import std.string : toLower;

enum DocumentKind { unsupported, pdf, image, text, docx, xlsx, pptx }

/// Display formats supported by the local viewer; extension is only a hint.
DocumentKind documentKind(string filename) {
    switch (filename.extension.toLower()) {
        case ".pdf": return DocumentKind.pdf;
        case ".docx": return DocumentKind.docx;
        case ".xlsx": return DocumentKind.xlsx;
        case ".pptx": return DocumentKind.pptx;
        case ".png": case ".jpg": case ".jpeg": case ".webp":
        case ".gif": case ".bmp": return DocumentKind.image;
        case ".txt": case ".md": case ".csv": case ".json":
        case ".xml": case ".html": case ".htm": case ".log":
            return DocumentKind.text;
        default: return DocumentKind.unsupported;
    }
}

/// One viewer per page. Serve the corresponding local frontend adapter.
enum documentViewerMarkup = q"HTML
<section class="card"><div class="card-body">
<label for="document-file" class="form-label">Open local document</label>
<input id="document-file" class="form-control" type="file" accept=".pdf,.png,.jpg,.jpeg,.webp,.gif,.bmp,.txt,.md,.csv,.json,.xml,.html,.htm,.log,.docx,.xlsx,.pptx">
<div class="d-flex flex-wrap gap-2 align-items-center mt-3">
<button id="prev" class="btn" disabled>Previous</button><button id="next" class="btn" disabled>Next</button>
<span id="page" aria-live="polite">0 / 0</span>
<button id="minus" class="btn" disabled>Zoom -</button><button id="plus" class="btn" disabled>Zoom +</button>
<button id="rotate" class="btn" disabled>Rotate</button><button id="close" class="btn" disabled>Close</button>
</div><p id="status" role="status" class="mt-2">Select a document.</p>
<div class="overflow-auto bg-secondary-lt p-2"><canvas id="canvas" aria-label="Document page" hidden></canvas><pre id="document-text" hidden></pre><section id="presentation-panel" hidden></section><article id="word-panel" class="card card-body" hidden></article><section id="sheet-panel" hidden><div class="row g-2 mb-3"><div class="col-md-6"><label for="sheet-select" class="form-label">Worksheet</label><select id="sheet-select" class="form-select"></select></div><div class="col-md-6"><label for="sheet-filter" class="form-label">Filter rows</label><input id="sheet-filter" class="form-control" type="search"></div></div><p id="sheet-count" role="status"></p><div id="sheet-table" class="table-responsive"></div></section></div>
</div></section>
HTML";

/// Optional capture panel; the viewer remains read-only and no PDF is modified.
enum documentSignatureMarkup = q"HTML
<section id="document-signature" class="card mt-3" hidden><div class="card-body">
<h2 class="card-title">Handwritten document mark</h2>
<p class="text-secondary">This creates a separate coordinate record for the exact document bytes, not a digital signature or identity proof. The document is unchanged.</p>
<p class="text-break"><strong>Document SHA-256:</strong> <code id="document-mark-digest"></code></p>
<canvas id="document-mark-pad" class="border rounded bg-white document-mark-pad" width="640" height="200" aria-label="Handwritten mark drawing area"></canvas>
<div class="d-flex flex-wrap gap-2 mt-2">
<button id="document-mark-undo" class="btn" disabled>Undo stroke</button>
<button id="document-mark-clear" class="btn" disabled>Clear</button>
<button id="document-mark-export" class="btn btn-primary" disabled>Show mark record</button>
</div>
<p id="document-mark-status" role="status" class="mt-2"></p>
<label for="document-mark-json" class="form-label">Separate JSON record (copy manually)</label>
<textarea id="document-mark-json" class="form-control" rows="5" readonly></textarea>
<section id="pdf-visual-mark" class="mt-3 border-top pt-3" hidden>
<h3 class="h4">Visual PDF copy</h3>
<p>Choose a position on the displayed PDF page. Choose an image-only copy or an experimental vector copy for simple PDFs. Neither is a digital signature or a sanitization tool; interactive features are not supported.</p>
<div class="d-flex flex-wrap gap-2">
<button id="pdf-mark-place" class="btn" disabled>Place mark on this page</button>
<button id="pdf-mark-remove" class="btn" disabled>Remove placement</button>
<button id="pdf-mark-build" class="btn btn-primary" disabled>Prepare image-only PDF copy</button>
<button id="pdf-mark-vector" class="btn" disabled>Prepare vector PDF copy (experimental)</button>
<a id="pdf-mark-download" class="btn btn-outline-primary" download="visually-marked-copy.pdf" hidden>Save PDF copy</a>
</div>
<p id="pdf-mark-status" role="status" class="mt-2 mb-0"></p>
</section>
<p class="text-secondary mt-2 mb-0">Nothing is saved or sent automatically. Use an alternative approval process if you cannot draw.</p>
</div></section>
HTML";

private string buildDocumentViewerPage(bool capture) {
    import std.array : replace;
    auto viewer = capture ? documentViewerMarkup.replace(
        `<canvas id="canvas" aria-label="Document page" hidden></canvas>`,
        `<div class="document-page-stack"><canvas id="canvas" aria-label="Document page" hidden></canvas><canvas id="document-mark-overlay" aria-hidden="true" hidden></canvas></div>`) : documentViewerMarkup;
    return "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\">"
        ~ "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">"
        ~ "<title>Document Viewer</title><link rel=\"stylesheet\" href=\"/style.css\"></head>"
        ~ "<body><main class=\"container-xl py-3\"><h1>Document Viewer</h1>"
        ~ viewer ~ (capture ? documentSignatureMarkup : "") ~ "</main><script type=\"module\" src=\"/app.js\"></script></body></html>";
}

string documentViewerPage() { return buildDocumentViewerPage(false); }
/// Host must serve the signature widget and controller in the local app.js bundle.
string documentViewerPageWithSignatureCapture() { return buildDocumentViewerPage(true); }

unittest {
    import std.algorithm.searching : canFind;
    assert(documentKind("Report.PDF") == DocumentKind.pdf);
    assert(documentKind("photo.png") == DocumentKind.image);
    assert(documentKind("page.html") == DocumentKind.text);
    assert(documentKind("file.svg") == DocumentKind.unsupported);
    assert(documentKind("file.docx") == DocumentKind.docx);
    assert(documentKind("file.XLSX") == DocumentKind.xlsx);
    assert(documentKind("file.pptx") == DocumentKind.pptx);
    assert(documentKind("file.docm") == DocumentKind.unsupported);
    assert(documentViewerPage().canFind("document-file"));
    assert(!documentViewerPage().canFind("document-mark-pad"));
    assert(documentViewerPageWithSignatureCapture().canFind("document-mark-pad"));
    assert(documentViewerPageWithSignatureCapture().canFind("pdf-mark-build"));
    assert(documentViewerPageWithSignatureCapture().canFind("pdf-mark-vector"));
}
