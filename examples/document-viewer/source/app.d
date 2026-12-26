module app;
import vibe.webview;
import vibe.webview.resources;
import vibe.webview.capabilities;
import vibe.webview.document_viewer;
import vibe.http.router : URLRouter;

URLRouter createRouter() {
    auto router = new URLRouter;
    auto assets = new ResourceRegistry;
    assets.addText("/", documentViewerPageWithSignatureCapture());
    assets.addText("/app.js", import("signature-pad.js") ~ "\n" ~ import("document-signature.mjs") ~ "\n" ~ import("pdf-visual-mark.mjs") ~ "\n" ~ import("pdf-vector-mark.mjs") ~ "\n" ~ import("document.js"));
    assets.addText("/office.mjs", import("office.mjs"));
    assets.addText("/presentation.mjs", import("presentation.mjs"));
    assets.addText("/style.css", import("style.css") ~ "\n" ~ import("document-signature.css"));
    assets.addText("/pdf.mjs", import("pdf.mjs"));
    assets.addText("/pdf.worker.mjs", import("pdf.worker.mjs"));
    assets.addText("/pdf-lib.mjs", import("pdf-lib.mjs"));
    assets.addText("/api/pdf-lib-license", import("pdf-lib-license.txt"), "text/plain");
    assets.addText("/api/pdf-license", import("pdf-license.txt"), "text/plain");
    mountResources(router, assets);
    return router;
}

void main() {
    DesktopSettings settings;
    settings.title = "Offline Document Viewer";
    settings.port = 18793;
    auto app = new DesktopApplication(settings, &createRouter);
    app.enableLocalPdfDownloads(DesktopCapabilities.grant(DesktopCapability.saveFileDialog));
    app.run();
}
