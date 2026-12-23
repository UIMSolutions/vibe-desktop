/// Minimal tour of `vibe.desktop.i18n`:
/// - application catalogs (JSON) layered over the built-in catalogs
/// - parameter substitution, plural rules, number and date formatting
/// - Accept-Language negotiation and a frontend catalog endpoint
module app;

import vibe.desktop;
import vibe.desktop.i18n;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import std.conv : to;
import std.json : JSONValue;

private DesktopTranslations createTranslations() {
    auto i18n = new DesktopTranslations(DesktopLanguage.english);
    i18n.addJson(DesktopLanguage.english, import("en.json"));
    i18n.addJson(DesktopLanguage.german, import("de.json"));
    return i18n;
}

private __gshared DesktopLanguage startLanguage;

URLRouter createRouter() {
    auto i18n = createTranslations();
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
    // Catalog for client-side rendering (raw {parameter} patterns).
    router.get("/api/catalog/:lang", (HTTPServerRequest req, HTTPServerResponse res) {
        auto lang = parseDesktopLanguage(req.params["lang"]);
        res.writeBody(i18n.catalogJson(lang).toString, "application/json; charset=UTF-8");
    });
    // Server-side formatting: one call returns everything the page shows.
    router.get("/api/demo", (HTTPServerRequest req, HTTPServerResponse res) {
        import std.datetime : Clock, Date;
        auto lang = requestLanguage(req.query.get("lang", ""), "", "", startLanguage);
        long count = 1;
        try count = req.query.get("count", "1").to!long;
        catch (Exception) count = 0;
        auto name = req.query.get("name", "");
        if (!name.length) name = lang == DesktopLanguage.german ? "Gast" : "Guest";
        auto missing = i18n.coverage(DesktopLanguage.german).missing;
        res.writeBody(JSONValue([
            "language": JSONValue(cast(string) lang),
            "negotiated": JSONValue(cast(string) negotiateLanguage(req.headers.get("Accept-Language", ""), startLanguage)),
            "greeting": JSONValue(i18n.translate("demo.greeting", lang, ["name": name])),
            "files": JSONValue(i18n.plural("demo.files", lang, count)),
            "number": JSONValue(i18n.number(1234567, lang)),
            "date": JSONValue(i18n.date(cast(Date) Clock.currTime, lang)),
            "coverage": JSONValue(missing.length ? missing.to!string : i18n.translate("demo.none", lang)),
        ]).toString, "application/json; charset=UTF-8");
    });
    return router;
}

void main() {
    DesktopSettings settings;
    settings.title = "Localization basics / Lokalisierung";
    settings.port = 18791;
    settings.width = 900;
    settings.height = 640;
    settings = settings.withEnvironment(); // VIBE_DESKTOP_LANGUAGE / LANG choose the start language
    startLanguage = settings.language;
    new DesktopApplication(settings, &createRouter).run();
}

unittest {
    auto i18n = createTranslations();
    assert(i18n.coverage(DesktopLanguage.german).missing.length == 0);
    assert(i18n.plural("demo.files", DesktopLanguage.german, 2) == "2 Dateien ausgewählt");
    assert(i18n.translate("demo.greeting", DesktopLanguage.english, ["name": "Ada"]) == "Hello Ada, welcome back!");
}
