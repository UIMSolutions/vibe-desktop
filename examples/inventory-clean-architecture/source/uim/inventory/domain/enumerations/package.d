module uim.inventory.domain.enumerations;

/// Lifecycle of a product. Archived products are read-only.
enum ProductStatus : string {
    active = "active",
    archived = "archived",
}

/// Stock level classification computed by the domain service.
enum StockLevel : string {
    ok = "ok",
    low = "low",
    empty = "empty",
}
