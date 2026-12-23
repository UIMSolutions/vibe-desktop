module uim.inventory.persistence.mappers;

import uim.inventory.domain;
import uim.inventory.persistence.records : ProductRecord;
import std.conv : to;
import std.json : JSONValue;

/// Converts between domain entities, storage records and JSON.
struct ProductMapper {
    static ProductRecord toRecord(const Product p) {
        return ProductRecord(p.id, p.sku.toString, p.name, p.price.cents, p.price.currency,
            p.quantity, p.minimumStock, cast(string) p.status);
    }

    static Product toEntity(ProductRecord r) {
        return new Product(r.id, Sku(r.sku), r.name, Money(r.priceCents, r.currency),
            r.quantity, r.minimumStock, r.status.to!ProductStatus);
    }

    static JSONValue toJson(ProductRecord r) {
        return JSONValue([
            "id": JSONValue(r.id), "sku": JSONValue(r.sku), "name": JSONValue(r.name),
            "priceCents": JSONValue(r.priceCents), "currency": JSONValue(r.currency),
            "quantity": JSONValue(r.quantity), "minimumStock": JSONValue(r.minimumStock),
            "status": JSONValue(r.status)
        ]);
    }

    static ProductRecord fromJson(JSONValue j) {
        return ProductRecord(j["id"].str, j["sku"].str, j["name"].str, j["priceCents"].integer,
            j["currency"].str, j["quantity"].integer, j["minimumStock"].integer, j["status"].str);
    }
}

unittest {
    auto p = new Product("7", Sku("XY-9"), "Widget", Money(990), 4, 1);
    auto back = ProductMapper.toEntity(ProductMapper.fromJson(ProductMapper.toJson(ProductMapper.toRecord(p))));
    assert(back.sku.toString == "XY-9" && back.price.cents == 990 && back.quantity == 4);
}
