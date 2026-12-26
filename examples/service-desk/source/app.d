/// Composition root of the service desk example.
module app;

import uim.servicedesk.application.dtos : OpenTicketRequest;
import uim.servicedesk.application.usecases : TicketInteractor;
import uim.servicedesk.infrastructure.configuration : loadSettings;
import uim.servicedesk.persistence.repositories : MemoryTicketRepository;
import uim.servicedesk.presentation.http : TicketApi, serviceDeskTranslations;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.webview;

private __gshared DesktopSettings settings;

URLRouter createRouter() {
    auto core = new TicketInteractor(new MemoryTicketRepository);
    core.open(OpenTicketRequest("Printer on floor 2 is offline", "high"));
    core.open(OpenTicketRequest("New laptop for onboarding", "normal"));
    core.start(1, "Alex");
    auto router = new URLRouter;
    router.get("/", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(import("index.html"), "text/html; charset=UTF-8");
    });
    router.get("/app.js", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(import("app.js"), "application/javascript; charset=UTF-8");
    });
    router.get("/style.css", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(import("style.css"), "text/css; charset=UTF-8");
    });
    new TicketApi(core, serviceDeskTranslations(), settings.language).register(router);
    return router;
}

void main() {
    settings = loadSettings();
    new DesktopApplication(settings, &createRouter).run();
}
