module uim.inventory.domain.entities;

import uim.inventory.domain.enumerations;
import uim.inventory.domain.exceptions;
import uim.inventory.domain.types;

/// Aggregate root: a product with its stock. All invariants are enforced here.
final class Product {
    immutable string id;
    immutable Sku sku;
    private string name_;
    private Money price_;
    private long quantity_;
    private long minimumStock_;
    private ProductStatus status_ = ProductStatus.active;

    this(string id, Sku sku, string name, Money price, long quantity, long minimumStock,
        ProductStatus status = ProductStatus.active) {
        if (!id.length) throw new DomainException("error.id.missing");
        this.id = id;
        this.sku = sku;
        rename(name);
        price_ = price;
        if (quantity < 0) throw new DomainException("error.stock.negative");
        if (minimumStock < 0) throw new DomainException("error.minimum.negative");
        quantity_ = quantity;
        minimumStock_ = minimumStock;
        status_ = status;
    }

    string name() const { return name_; }
    Money price() const { return price_; }
    long quantity() const { return quantity_; }
    long minimumStock() const { return minimumStock_; }
    ProductStatus status() const { return status_; }
    bool isArchived() const { return status_ == ProductStatus.archived; }

    void rename(string value) {
        import std.string : strip;
        auto v = value.strip;
        if (v.length < 2 || v.length > 80) throw new DomainException("error.name.length");
        name_ = v;
    }

    /// Book goods in (delta > 0) or out (delta < 0).
    void adjustStock(long delta) {
        import std.conv : to;
        ensureActive();
        if (delta == 0) throw new DomainException("error.stock.zeroDelta");
        if (quantity_ + delta < 0)
            throw new DomainException("error.stock.insufficient",
                ["available": quantity_.to!string, "requested": (-delta).to!string]);
        quantity_ += delta;
    }

    void archive() {
        ensureActive();
        status_ = ProductStatus.archived;
    }

    private void ensureActive() const {
        if (isArchived) throw new DomainException("error.product.archived", ["sku": sku.toString]);
    }
}

unittest {
    import std.exception : assertThrown;
    auto p = new Product("1", Sku("AB-1"), "Bolt", Money(10), 5, 2);
    p.adjustStock(-5);
    assert(p.quantity == 0);
    assertThrown!DomainException(p.adjustStock(-1));
    p.archive();
    assertThrown!DomainException(p.adjustStock(1));
    assertThrown!DomainException(p.archive());
}
