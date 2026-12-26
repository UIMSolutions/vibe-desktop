module uim.inventory.presentation.web;

import uim.inventory.application.services : LocalizationService;
import uim.inventory.presentation.http : languageOf;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, render;
import vibe.webview.i18n;

/// Server-side rendered pages (Diet templates in `views/`, styled with Tabler).
/// The page shell is rendered in the negotiated language; data is loaded by
/// `app.js` from the token-protected REST API.
final class InventoryPages {
    private LocalizationService l10n;
    private DesktopLanguage fallback;

    this(LocalizationService l10n, DesktopLanguage fallback) {
        this.l10n = l10n;
        this.fallback = fallback;
    }

    void register(URLRouter router) {
        router.get("/", &index);
        router.get("/index.html", &index);
        router.get("/app.js", (req, res) {
            res.writeBody(import("app.js"), "application/javascript; charset=UTF-8");
        });
        router.get("/style.css", (req, res) {
            enum css = import("tabler.min.css") ~ "\n" ~ import("app.css");
            res.writeBody(css, "text/css; charset=UTF-8");
        });
    }

    private void index(HTTPServerRequest req, HTTPServerResponse res) {
        auto lang = cast(string) languageOf(req, fallback);
        auto language = parseDesktopLanguage(lang);
        string t(string key) { return l10n.t(key, language); }
        immutable languages = ["en", "de"];
        res.headers["Content-Language"] = lang;
        res.render!("index.dt", lang, t, languages);
    }
}
