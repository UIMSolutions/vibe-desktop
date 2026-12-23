module uim.inventory.application.usecases;

import uim.inventory.application.dtos;
import uim.inventory.domain;
import uim.inventory.ports.repositories : ProductRepository;
import uim.inventory.ports.usecases : InventoryUseCases;

/// Interactor implementing the driving port on top of the driven ports.
final class InventoryInteractor : InventoryUseCases {
    private ProductRepository repository;

    this(ProductRepository repository) {
        assert(repository !is null);
        this.repository = repository;
    }

    ProductView[] listProducts(bool includeArchived = false) {
        ProductView[] result;
        foreach (p; repository.all())
            if (includeArchived || !p.isArchived) result ~= toView(p);
        return result;
    }

    ProductView getProduct(string id) { return toView(load(id)); }

    ProductView createProduct(CreateProductRequest request) {
        auto sku = Sku(request.sku);
        if (repository.existsSku(sku.toString))
            throw new DomainException("error.sku.duplicate", ["sku": sku.toString]);
        auto product = new Product(repository.nextId(), sku, request.name,
            Money(request.priceCents), request.quantity, request.minimumStock);
        repository.save(product);
        return toView(product);
    }

    ProductView adjustStock(string id, long delta) {
        auto product = load(id);
        product.adjustStock(delta);
        repository.save(product);
        return toView(product);
    }

    ProductView archiveProduct(string id) {
        auto product = load(id);
        product.archive();
        repository.save(product);
        return toView(product);
    }

    InventorySummary summary() {
        auto products = repository.all();
        InventorySummary s;
        s.currency = "EUR";
        foreach (p; products) {
            if (p.isArchived) { s.archivedProducts++; continue; }
            s.activeProducts++;
            if (StockValuation.level(p) != StockLevel.ok) s.lowStock++;
        }
        s.totalValueCents = StockValuation.total(products).cents;
        return s;
    }

    private Product load(string id) {
        auto product = repository.find(id);
        if (product is null) throw new NotFoundException(id);
        return product;
    }

    private static ProductView toView(const Product p) {
        return ProductView(p.id, p.sku.toString, p.name, p.price.cents, p.price.currency,
            p.quantity, p.minimumStock, StockValuation.value(p).cents,
            cast(string) p.status, cast(string) StockValuation.level(p));
    }
}

unittest {
    import std.exception : assertThrown;
    import uim.inventory.persistence.repositories : MemoryProductRepository;
    auto core = new InventoryInteractor(new MemoryProductRepository);
    auto p = core.createProduct(CreateProductRequest("ab-1", "Bolt", 25, 10, 3));
    assert(p.sku == "AB-1" && p.valueCents == 250);
    assertThrown!DomainException(core.createProduct(CreateProductRequest("AB-1", "Dup", 1, 1, 1)));
    assert(core.adjustStock(p.id, -8).stockLevel == "low");
    assert(core.summary().lowStock == 1);
    core.archiveProduct(p.id);
    assert(core.listProducts().length == 0);
    assert(core.listProducts(true).length == 1);
    assertThrown!NotFoundException(core.getProduct("missing"));
}
