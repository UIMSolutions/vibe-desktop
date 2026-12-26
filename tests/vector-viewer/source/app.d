module app;
import vibe.webview;
import vibe.webview.resources;
import vibe.webview.document_viewer;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import std.stdio : writeln, stdout;

URLRouter createRouter() {
    auto router = new URLRouter;
    auto assets = new ResourceRegistry;
    assets.addText("/", documentViewerPageWithSignatureCapture());
    assets.addText("/app.js", import("signature-pad.js") ~ "\n" ~ import("document-signature.mjs") ~ "\n" ~
        import("pdf-visual-mark.mjs") ~ "\n" ~ import("pdf-vector-mark.mjs") ~ "\n" ~ import("document.js") ~ "\n" ~ import("viewer-test.mjs"));
    assets.addText("/office.mjs", import("office.mjs"));
    assets.addText("/presentation.mjs", import("presentation.mjs"));
    assets.addText("/style.css", import("style.css") ~ "\n" ~ import("document-signature.css"));
    assets.addText("/pdf.mjs", import("pdf.mjs"));
    assets.addText("/pdf.worker.mjs", import("pdf.worker.mjs"));
    assets.addText("/pdf-lib.mjs", import("pdf-lib.mjs"));
    mountResources(router, assets);
    router.post("/api/pass", (HTTPServerRequest req, HTTPServerResponse res) {
        writeln("VECTOR_VIEWER_PASS"); stdout.flush();
        res.writeBody("ok", "text/plain");
    });
    router.post("/api/fail", (HTTPServerRequest req, HTTPServerResponse res) {
        writeln("VECTOR_VIEWER_FAIL"); stdout.flush();
        res.writeBody("failed", "text/plain");
    });
    return router;
}

void main() {
    DesktopSettings settings;
    settings.port = 18795;
    (new DesktopApplication(settings, &createRouter)).run();
}
