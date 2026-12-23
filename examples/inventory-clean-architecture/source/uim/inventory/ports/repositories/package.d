module uim.inventory.ports.repositories;

import uim.inventory.domain.entities : Product;

/// Driven port: persistence of the Product aggregate.
interface ProductRepository {
    /// All products ordered by SKU.
    Product[] all();
    /// Returns null if unknown.
    Product find(string id);
    bool existsSku(string sku);
    void save(Product product);
    /// A new unique identifier.
    string nextId();
}
