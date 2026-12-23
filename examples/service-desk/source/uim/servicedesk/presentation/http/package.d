module uim.servicedesk.presentation.http;

import uim.servicedesk.application.dtos;
import uim.servicedesk.domain.exceptions : TicketException;
import uim.servicedesk.ports.usecases : TicketUseCases;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.webview.i18n;
import std.conv : to;
import std.json : JSONValue, JSONType, parseJSON;

/// Loads the application catalogs (JSON) on top of the vibe-desktop built-ins.
DesktopTranslations serviceDeskTranslations() {
    auto i18n = new DesktopTranslations;
    i18n.addJson(DesktopLanguage.english, import("i18n/en.json"));
    i18n.addJson(DesktopLanguage.german, import("i18n/de.json"));
    return i18n;
}

/// REST adapter. Every response is localized for the request language.
final class TicketApi {
    private TicketUseCases core;
    private DesktopTranslations i18n;
    private DesktopLanguage fallback;

    this(TicketUseCases core, DesktopTranslations i18n, DesktopLanguage fallback) {
        this.core = core; this.i18n = i18n; this.fallback = fallback;
    }

    void register(URLRouter router) {
        router.get("/api/config", (HTTPServerRequest req, HTTPServerResponse res) {
            auto lang = language(req);
            send(res, JSONValue(["language": JSONValue(cast(string) lang), "catalog": i18n.catalogJson(lang)]));
        });
        router.get("/api/tickets", (HTTPServerRequest req, HTTPServerResponse res) {
            run(req, res, (lang) {
                JSONValue[] items;
                foreach (t; core.list(req.query.get("status", ""))) items ~= json(t, lang);
                return JSONValue(items);
            });
        });
        router.post("/api/tickets", (HTTPServerRequest req, HTTPServerResponse res) {
            run(req, res, (lang) {
                auto body = payload(req);
                res.statusCode = 201;
                return json(core.open(OpenTicketRequest(text(body, "subject"), text(body, "priority"))), lang);
            });
        });
        router.post("/api/tickets/:number/:action", (HTTPServerRequest req, HTTPServerResponse res) {
            run(req, res, (lang) {
                auto number = req.params["number"].to!ulong;
                auto body = payload(req);
                switch (req.params["action"]) {
                    case "start": return json(core.start(number, text(body, "assignee")), lang);
                    case "resolve": return json(core.resolve(number, text(body, "resolution")), lang);
                    case "reopen": return json(core.reopen(number), lang);
                    case "close": return json(core.close(number), lang);
                    default: throw new Exception("unknown action");
                }
            });
        });
    }

    private DesktopLanguage language(HTTPServerRequest req) {
        return requestLanguage(req.query.get("lang", ""), req.headers.get("X-Desktop-Language", ""),
            req.headers.get("Accept-Language", ""), fallback);
    }

    private void run(HTTPServerRequest req, HTTPServerResponse res, JSONValue delegate(DesktopLanguage) handler) {
        auto lang = language(req);
        try send(res, handler(lang));
        catch (TicketException e) {
            string[string] p;
            foreach (k, v; e.parameters) p[k] = k == "from" || k == "to" ? i18n.translate("status." ~ v, lang) : v;
            res.statusCode = e.messageKey == "error.ticket.notFound" ? 404 : 422;
            send(res, JSONValue(["error": i18n.translate(e.messageKey, lang, p)]));
        } catch (Exception) {
            res.statusCode = 400;
            send(res, JSONValue(["error": i18n.translate("error.request", lang)]));
        }
    }

    private JSONValue json(TicketView t, DesktopLanguage lang) {
        import std.datetime.systime : SysTime;
        import std.datetime : Date;
        import std.format : format;
        string when(string iso) {
            auto time = SysTime.fromISOExtString(iso);
            return i18n.date(cast(Date) time, lang) ~ format(" %02d:%02d", time.hour, time.minute);
        }
        JSONValue[] actions;
        foreach (a; t.actions)
            actions ~= JSONValue(["id": JSONValue(a), "label": JSONValue(i18n.translate("action." ~ a, lang))]);
        return JSONValue([
            "number": JSONValue(t.number), "subject": JSONValue(t.subject),
            "priority": JSONValue(t.priority), "priorityText": JSONValue(i18n.translate("priority." ~ t.priority, lang)),
            "status": JSONValue(t.status), "statusText": JSONValue(i18n.translate("status." ~ t.status, lang)),
            "assignee": JSONValue(t.assignee), "resolution": JSONValue(t.resolution),
            "createdText": JSONValue(when(t.createdAt)), "dueText": JSONValue(when(t.dueAt)),
            "overdue": JSONValue(t.overdue), "actions": JSONValue(actions)
        ]);
    }

    private static void send(HTTPServerResponse res, JSONValue value) {
        res.writeBody(value.toString, "application/json; charset=UTF-8");
    }

    private static JSONValue payload(HTTPServerRequest req) {
        import vibe.stream.operations : readAllUTF8;
        auto text = req.bodyReader.readAllUTF8(false, 16 * 1024);
        if (!text.length) return JSONValue(string[string].init);
        auto doc = parseJSON(text);
        if (doc.type != JSONType.object) throw new Exception("object expected");
        return doc;
    }

    private static string text(JSONValue body, string name) {
        auto v = name in body.object;
        return v is null || v.type != JSONType.string ? "" : v.str;
    }
}

unittest {
    auto i18n = serviceDeskTranslations();
    assert(i18n.coverage(DesktopLanguage.german).missing.length == 0);
    assert(i18n.translate("error.transition", DesktopLanguage.german, ["from": "Offen", "to": "Geschlossen"])
        == "Statuswechsel von „Offen“ nach „Geschlossen“ ist nicht erlaubt.");
}
