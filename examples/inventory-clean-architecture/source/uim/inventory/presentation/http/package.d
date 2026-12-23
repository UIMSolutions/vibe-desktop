module uim.inventory.presentation.http;

import uim.inventory.application.dtos;
import uim.inventory.application.services : LocalizationService;
import uim.inventory.domain.exceptions : DomainException, NotFoundException;
import uim.inventory.infrastructure.monitoring : RequestMetrics;
import uim.inventory.ports.usecases : InventoryUseCases;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.webview.i18n;
import std.json : JSONValue, JSONType, parseJSON;

/// Language of a request: ?lang=, X-Desktop-Language, Accept-Language, default.
DesktopLanguage languageOf(HTTPServerRequest req, DesktopLanguage fallback) {
    return requestLanguage(req.query.get("lang", ""), req.headers.get("X-Desktop-Language", ""),
        req.headers.get("Accept-Language", ""), fallback);
}

/// JSON REST adapter for the inventory use cases.
final class InventoryApi {
    private InventoryUseCases core;
    private LocalizationService l10n;
    private RequestMetrics metrics;
    private DesktopLanguage fallback;

    this(InventoryUseCases core, LocalizationService l10n, RequestMetrics metrics, DesktopLanguage fallback) {
        this.core = core; this.l10n = l10n; this.metrics = metrics; this.fallback = fallback;
    }

    void register(URLRouter router) {
        router.get("/api/i18n", (HTTPServerRequest req, HTTPServerResponse res) { send(res, l10n.catalog(languageOf(req, fallback))); });
        router.get("/api/metrics", (HTTPServerRequest req, HTTPServerResponse res) { send(res, metrics.toJson()); });
        router.get("/api/summary", (HTTPServerRequest req, HTTPServerResponse res) {
            guarded(req, res, (DesktopLanguage lang) => summaryJson(core.summary(), lang));
        });
        router.get("/api/products", (HTTPServerRequest req, HTTPServerResponse res) {
            guarded(req, res, (DesktopLanguage lang) {
                JSONValue[] items;
                foreach (p; core.listProducts(req.query.get("archived", "") == "1")) items ~= productJson(p, lang);
                return JSONValue(items);
            });
        });
        router.get("/api/products/:id", (HTTPServerRequest req, HTTPServerResponse res) {
            guarded(req, res, (DesktopLanguage lang) => productJson(core.getProduct(req.params["id"]), lang));
        });
        router.post("/api/products", (HTTPServerRequest req, HTTPServerResponse res) {
          guarded(req, res, (DesktopLanguage lang) {
            auto body = readJson(req);
            auto view = core.createProduct(CreateProductRequest(
                field(body, "sku"), field(body, "name"), integer(body, "priceCents"),
                integer(body, "quantity"), integer(body, "minimumStock")));
            metrics.event("product created " ~ view.sku);
            res.statusCode = 201;
            return productJson(view, lang);
          });
        });
        router.post("/api/products/:id/stock", (HTTPServerRequest req, HTTPServerResponse res) {
            guarded(req, res, (DesktopLanguage lang) =>
                productJson(core.adjustStock(req.params["id"], integer(readJson(req), "delta")), lang));
        });
        router.post("/api/products/:id/archive", (HTTPServerRequest req, HTTPServerResponse res) {
            guarded(req, res, (DesktopLanguage lang) => productJson(core.archiveProduct(req.params["id"]), lang));
        });
    }

    /// Executes a handler and maps exceptions to localized HTTP errors.
    private void guarded(HTTPServerRequest req, HTTPServerResponse res,
        JSONValue delegate(DesktopLanguage) handler) {
        auto lang = languageOf(req, fallback);
        try {
            send(res, handler(lang));
        } catch (NotFoundException e) {
            res.statusCode = 404;
            send(res, JSONValue(["error": l10n.error(e, lang)]));
        } catch (DomainException e) {
            res.statusCode = 422;
            send(res, JSONValue(["error": l10n.error(e, lang)]));
        } catch (Exception e) {
            metrics.failure(e.msg);
            res.statusCode = 400;
            send(res, JSONValue(["error": l10n.t("error.request.invalid", lang)]));
        }
    }

    private static void send(HTTPServerResponse res, JSONValue value) {
        res.writeBody(value.toString, "application/json; charset=UTF-8");
    }

    private JSONValue productJson(ProductView p, DesktopLanguage lang) {
        return JSONValue([
            "id": JSONValue(p.id), "sku": JSONValue(p.sku), "name": JSONValue(p.name),
            "priceCents": JSONValue(p.priceCents), "quantity": JSONValue(p.quantity),
            "minimumStock": JSONValue(p.minimumStock), "status": JSONValue(p.status),
            "stockLevel": JSONValue(p.stockLevel),
            "priceText": JSONValue(l10n.money(p.priceCents, p.currency, lang)),
            "valueText": JSONValue(l10n.money(p.valueCents, p.currency, lang)),
            "quantityText": JSONValue(l10n.number(p.quantity, lang)),
            "statusText": JSONValue(l10n.t("status." ~ p.status, lang)),
            "stockLevelText": JSONValue(l10n.t("stock." ~ p.stockLevel, lang))
        ]);
    }

    private JSONValue summaryJson(InventorySummary s, DesktopLanguage lang) {
        return JSONValue([
            "activeProducts": JSONValue(s.activeProducts),
            "archivedProducts": JSONValue(s.archivedProducts),
            "lowStock": JSONValue(s.lowStock),
            "totalValueCents": JSONValue(s.totalValueCents),
            "totalValueText": JSONValue(l10n.money(s.totalValueCents, s.currency, lang)),
            "activeText": JSONValue(l10n.plural("summary.products", lang, s.activeProducts)),
            "lowStockText": JSONValue(l10n.plural("summary.lowStock", lang, s.lowStock))
        ]);
    }

    private static JSONValue readJson(HTTPServerRequest req) {
        import vibe.stream.operations : readAllUTF8;
        auto doc = parseJSON(req.bodyReader.readAllUTF8(false, 64 * 1024));
        if (doc.type != JSONType.object) throw new Exception("JSON object expected");
        return doc;
    }

    private static string field(JSONValue body, string name) {
        auto v = name in body.object;
        return v is null || v.type != JSONType.string ? "" : v.str;
    }

    private static long integer(JSONValue body, string name) {
        auto v = name in body.object;
        if (v is null || v.type != JSONType.integer) throw new Exception(name ~ " must be an integer");
        return v.integer;
    }
}
