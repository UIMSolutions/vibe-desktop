/// Composition root of the inventory example.
///
/// Wires the hexagon: configuration → persistence adapter → interactor →
/// presentation adapters (desktop web UI + REST, or CLI).
module app;

import uim.inventory.application.dtos : CreateProductRequest;
import uim.inventory.application.services : LocalizationService;
import uim.inventory.application.usecases : InventoryInteractor;
import uim.inventory.infrastructure.configuration : AppConfig, StorageKind;
import uim.inventory.infrastructure.logging : AppLogger;
import uim.inventory.infrastructure.monitoring : RequestMetrics;
import uim.inventory.persistence.repositories : MemoryProductRepository, FileProductRepository;
import uim.inventory.ports.repositories : ProductRepository;
import uim.inventory.ports.usecases : InventoryUseCases;
import uim.inventory.presentation.cli : runCli;
import uim.inventory.presentation.http : InventoryApi;
import uim.inventory.presentation.web : InventoryPages;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import std.conv : to;
import vibe.webview;

/// Written once in main() before the backend thread starts; read-only afterwards.
private __gshared AppConfig config;

private InventoryUseCases createCore() {
    ProductRepository repository = config.storage == StorageKind.filesystem
        ? new FileProductRepository(config.dataPath)
        : new MemoryProductRepository;
    auto core = new InventoryInteractor(repository);
    if (config.seedDemoData && core.listProducts(true).length == 0) {
        core.createProduct(CreateProductRequest("BOLT-M8", "Hex bolt M8 × 40", 35, 1200, 200));
        core.createProduct(CreateProductRequest("NUT-M8", "Hex nut M8", 8, 150, 250));
        core.createProduct(CreateProductRequest("DRILL-18V", "Cordless drill 18 V", 12900, 6, 5));
        core.createProduct(CreateProductRequest("GLOVE-L", "Work gloves size L", 450, 0, 20));
    }
    return core;
}

/// Runs on the backend thread: all thread-local state is created here.
URLRouter createRouter() {
    auto log = AppLogger("inventory");
    auto metrics = new RequestMetrics;
    auto l10n = new LocalizationService;
    auto core = createCore();
    auto router = new URLRouter;
    router.any("*", (HTTPServerRequest req, HTTPServerResponse res) {
        metrics.request(req.method.to!string, req.requestPath.toString);
    });
    new InventoryPages(l10n, config.desktop.language).register(router);
    new InventoryApi(core, l10n, metrics, config.desktop.language).register(router);
    log.info("router ready, storage=" ~ cast(string) config.storage);
    return router;
}

int main(string[] args) {
    import std.algorithm.searching : countUntil;
    config = AppConfig.load();
    auto cli = args.countUntil("--cli");
    if (cli >= 0)
        return runCli(args[cli + 1 .. $], createCore(), new LocalizationService, config.desktop.language);
    new DesktopApplication(config.desktop, &createRouter).run();
    return 0;
}

