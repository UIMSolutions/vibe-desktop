module uim.inventory.application.dtos;

/// Input of the "create product" use case (unvalidated user data).
struct CreateProductRequest {
    string sku;
    string name;
    long priceCents;
    long quantity;
    long minimumStock;
}

/// Language-neutral product view. Formatting happens in presentation.
struct ProductView {
    string id;
    string sku;
    string name;
    long priceCents;
    string currency;
    long quantity;
    long minimumStock;
    long valueCents;
    string status;     // ProductStatus value
    string stockLevel; // StockLevel value
}

/// Aggregated inventory figures.
struct InventorySummary {
    size_t activeProducts;
    size_t archivedProducts;
    size_t lowStock;
    long totalValueCents;
    string currency;
}
