module uim.inventory.persistence.records;

/// Technical storage model of a product (flat, serializable).
struct ProductRecord {
    string id;
    string sku;
    string name;
    long priceCents;
    string currency;
    long quantity;
    long minimumStock;
    string status;
}
