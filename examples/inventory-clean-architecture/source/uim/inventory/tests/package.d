/// Headless adapter tests: drive the URLRouter with in-memory requests,
/// without a native window or a listening socket.
module uim.inventory.tests;

version (unittest):

import uim.inventory.application.services : LocalizationService;
import uim.inventory.application.usecases : InventoryInteractor;
import uim.inventory.infrastructure.monitoring : RequestMetrics;
import uim.inventory.persistence.repositories : MemoryProductRepository;
import uim.inventory.presentation.http : InventoryApi;
import uim.inventory.presentation.web : InventoryPages;
import vibe.http.router : URLRouter;
import vibe.http.server;
import vibe.inet.message : InetHeaderMap;
import vibe.inet.url : URL;
import vibe.stream.memory : createMemoryOutputStream, createMemoryStream;
import vibe.webview.i18n : DesktopLanguage;

private struct Reply { int status; string body; }

private Reply call(URLRouter router, HTTPMethod method, string url, string[string] headers = null, string payload = null) {
    InetHeaderMap map;
    foreach (k, v; headers) map[k] = v;
    auto input = payload is null ? null : createMemoryStream(cast(ubyte[]) payload.dup, false);
    auto req = createTestHTTPServerRequest(URL("http://127.0.0.1" ~ url), method, map, input);
    auto output = createMemoryOutputStream();
    auto res = createTestHTTPServerResponse(output, null, TestHTTPResponseMode.bodyOnly);
    router.handleRequest(req, res);
    return Reply(res.statusCode, cast(string) output.data.idup);
}

private URLRouter testRouter() {
    import uim.inventory.application.dtos : CreateProductRequest;
    auto l10n = new LocalizationService;
    auto core = new InventoryInteractor(new MemoryProductRepository);
    core.createProduct(CreateProductRequest("BOLT-M8", "Bolt", 35, 1200, 200));
    auto router = new URLRouter;
    new InventoryPages(l10n, DesktopLanguage.english).register(router);
    new InventoryApi(core, l10n, new RequestMetrics, DesktopLanguage.english).register(router);
    return router;
}

unittest {
    import std.algorithm.searching : canFind;
    auto router = testRouter();

    auto de = call(router, HTTPMethod.GET, "/?lang=de");
    assert(de.status == 200);
    assert(de.body.canFind(`<html lang="de">`));
    assert(de.body.canFind("Lagerverwaltung"));
    assert(de.body.canFind("Artikel anlegen"));

    auto en = call(router, HTTPMethod.GET, "/", ["Accept-Language": "en-GB,en;q=0.8"]);
    assert(en.body.canFind("Create product") && !en.body.canFind("Lagerverwaltung"));

    auto list = call(router, HTTPMethod.GET, "/api/products", ["X-Desktop-Language": "de"]);
    assert(list.status == 200 && list.body.canFind("1.200") && list.body.canFind("420,00 €"));

    auto duplicate = call(router, HTTPMethod.POST, "/api/products", ["X-Desktop-Language": "de"],
        `{"sku":"bolt-m8","name":"Again","priceCents":1,"quantity":1,"minimumStock":0}`);
    assert(duplicate.status == 422);
    assert(duplicate.body.canFind("existiert bereits"));

    auto missing = call(router, HTTPMethod.POST, "/api/products/999/archive");
    assert(missing.status == 404 && missing.body.canFind("was not found"));

    auto invalid = call(router, HTTPMethod.POST, "/api/products/1/stock", null, `{"delta":"x"}`);
    assert(invalid.status == 400 && invalid.body.canFind("The request is invalid"));
}
