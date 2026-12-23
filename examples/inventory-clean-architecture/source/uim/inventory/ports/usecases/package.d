module uim.inventory.ports.usecases;

import uim.inventory.application.dtos;

/// Driving port: everything an adapter (HTTP, web, CLI) may ask of the core.
interface InventoryUseCases {
    ProductView[] listProducts(bool includeArchived = false);
    ProductView getProduct(string id);
    ProductView createProduct(CreateProductRequest request);
    ProductView adjustStock(string id, long delta);
    ProductView archiveProduct(string id);
    InventorySummary summary();
}
