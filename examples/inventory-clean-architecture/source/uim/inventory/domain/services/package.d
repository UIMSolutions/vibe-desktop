module uim.inventory.domain.services;

import uim.inventory.domain.entities : Product;
import uim.inventory.domain.enumerations : StockLevel;
import uim.inventory.domain.types : Money;

/// Pure domain service: stock classification and valuation. No I/O.
struct StockValuation {
    static StockLevel level(const Product product) {
        if (product.quantity == 0) return StockLevel.empty;
        if (product.quantity <= product.minimumStock) return StockLevel.low;
        return StockLevel.ok;
    }

    static Money value(const Product product) {
        return product.price.times(product.quantity);
    }

    /// Total value of all active products.
    static Money total(const(Product)[] products) {
        Money sum = Money(0);
        foreach (p; products) if (!p.isArchived) sum = sum.plus(value(p));
        return sum;
    }
}

unittest {
    import uim.inventory.domain.types : Sku;
    auto a = new Product("1", Sku("AAA"), "Alpha", Money(150), 3, 5);
    auto b = new Product("2", Sku("BBB"), "Beta", Money(1000), 10, 2);
    assert(StockValuation.level(a) == StockLevel.low);
    assert(StockValuation.level(b) == StockLevel.ok);
    assert(StockValuation.total([a, b]).cents == 450 + 10000);
}
