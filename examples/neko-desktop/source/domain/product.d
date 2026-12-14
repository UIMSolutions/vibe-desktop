module domain.product;

import std.string : strip;

struct Product {
    long id;
    string number;
    string name;
    long stock;
}

final class InvalidProduct : Exception {
    this(string message) { super(message); }
}

Product validated(Product product) {
    product.number = product.number.strip;
    product.name = product.name.strip;
    if (!product.number.length || product.number.length > 40 ||
        !product.name.length || product.name.length > 200 ||
        product.stock < 0 || product.stock > 1_000_000_000)
        throw new InvalidProduct("Invalid product number, name or stock");
    foreach (c; product.number)
        if (!(c >= 'A' && c <= 'Z') && !(c >= 'a' && c <= 'z') &&
            !(c >= '0' && c <= '9') && c != '-' && c != '_')
            throw new InvalidProduct("Product number must be alphanumeric, dash or underscore");
    foreach (c; product.name)
        if (c == '\0') throw new InvalidProduct("Embedded NUL");
    return product;
}

interface ProductRepository {
    Product[] list();
    void add(Product product);
    bool update(Product product);
    bool remove(long id);
}

unittest {
    import std.exception : assertThrown;
    assert(validated(Product(0, " P-1 ", " Test ", 0)).number == "P-1");
    assertThrown!InvalidProduct(validated(Product(0, "P-1", "Test", -1)));
    assertThrown!InvalidProduct(validated(Product(0, "a b", "Test", 1)));
}
