module vibe.webview.document_viewer;

import std.path : extension;
import std.string : toLower;

enum DocumentKind { unsupported, pdf, image, text, docx, xlsx, pptx, odt, ods, odp }

/// Display formats supported by the local viewer; extension is only a hint.
DocumentKind documentKind(string filename) {
    switch (filename.extension.toLower()) {
        case ".pdf": return DocumentKind.pdf;
        case ".docx": return DocumentKind.docx;
        case ".xlsx": return DocumentKind.xlsx;
        case ".pptx": return DocumentKind.pptx;
        case ".odt": return DocumentKind.odt;
        case ".ods": return DocumentKind.ods;
        case ".odp": return DocumentKind.odp;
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
<input id="document-file" class="form-control" type="file" accept=".pdf,.png,.jpg,.jpeg,.webp,.gif,.bmp,.txt,.md,.csv,.json,.xml,.html,.htm,.log,.docx,.xlsx,.pptx,.odt,.ods,.odp">
<div class="d-flex flex-wrap gap-2 align-items-center mt-3">
<button id="prev" class="btn" disabled>Previous</button><button id="next" class="btn" disabled>Next</button>
<span id="page" aria-live="polite">0 / 0</span>
<button id="minus" class="btn" disabled>Zoom -</button><button id="plus" class="btn" disabled>Zoom +</button>
<button id="rotate" class="btn" disabled>Rotate</button><button id="close" class="btn" disabled>Close</button>
</div><p id="status" role="status" class="mt-2">Select a document.</p>
<div class="overflow-auto bg-secondary-lt p-2"><canvas id="canvas" aria-label="Document page" hidden></canvas><pre id="document-text" hidden></pre><section id="presentation-panel" hidden></section><article id="word-panel" class="card card-body" hidden></article><section id="sheet-panel" hidden><div class="row g-2 mb-3"><div class="col-md-6"><label for="sheet-select" class="form-label">Worksheet</label><select id="sheet-select" class="form-select"></select></div><div class="col-md-6"><label for="sheet-filter" class="form-label">Filter rows</label><input id="sheet-filter" class="form-control" type="search"></div></div><p id="sheet-count" role="status"></p><div id="sheet-table" class="table-responsive"></div></section></div>
</div></section>
HTML";

string documentViewerPage() {
    return "<!doctype html><html lang=\"en\"><head><meta charset=\"utf-8\">"
        ~ "<meta name=\"viewport\" content=\"width=device-width, initial-scale=1\">"
        ~ "<title>Document Viewer</title><link rel=\"stylesheet\" href=\"/style.css\"></head>"
        ~ "<body><main class=\"container-xl py-3\"><h1>Document Viewer</h1>"
        ~ documentViewerMarkup ~ "</main><script type=\"module\" src=\"/app.js\"></script></body></html>";
}

unittest {
    import std.algorithm.searching : canFind;
    assert(documentKind("Report.PDF") == DocumentKind.pdf);
    assert(documentKind("photo.png") == DocumentKind.image);
    assert(documentKind("page.html") == DocumentKind.text);
    assert(documentKind("file.svg") == DocumentKind.unsupported);
    assert(documentKind("file.docx") == DocumentKind.docx);
    assert(documentKind("file.XLSX") == DocumentKind.xlsx);
    assert(documentKind("file.pptx") == DocumentKind.pptx);
    assert(documentKind("file.ODT") == DocumentKind.odt);
    assert(documentKind("file.ods") == DocumentKind.ods);
    assert(documentKind("file.odp") == DocumentKind.odp);
    assert(documentKind("file.docm") == DocumentKind.unsupported);
    assert(documentViewerPage().canFind("document-file"));
}
