module uim.inventory.persistence.repositories;

import uim.inventory.domain.entities : Product;
import uim.inventory.persistence.mappers : ProductMapper;
import uim.inventory.persistence.records : ProductRecord;
import uim.inventory.ports.repositories : ProductRepository;
import std.algorithm : sort;
import std.conv : to;

/// In-memory adapter. Stores records (not entity references) so callers
/// cannot bypass `save` by mutating a returned object.
class MemoryProductRepository : ProductRepository {
    protected ProductRecord[string] records;
    protected ulong sequence;

    Product[] all() {
        Product[] result;
        foreach (r; records) result ~= ProductMapper.toEntity(r);
        result.sort!((a, b) => a.sku.toString < b.sku.toString);
        return result;
    }

    Product find(string id) {
        auto r = id in records;
        return r is null ? null : ProductMapper.toEntity(*r);
    }

    bool existsSku(string sku) {
        foreach (r; records) if (r.sku == sku) return true;
        return false;
    }

    void save(Product product) {
        records[product.id] = ProductMapper.toRecord(product);
    }

    string nextId() {
        do ++sequence; while ((sequence.to!string in records) !is null);
        return sequence.to!string;
    }
}

/// Filesystem adapter: a JSON document written atomically (temp file + rename).
final class FileProductRepository : MemoryProductRepository {
    private string path;

    this(string path) {
        import std.file : exists, readText;
        import std.json : parseJSON;
        this.path = path;
        if (exists(path)) {
            foreach (item; parseJSON(readText(path)).array) {
                auto r = ProductMapper.fromJson(item);
                ProductMapper.toEntity(r); // validate stored data against domain rules
                records[r.id] = r;
            }
        }
    }

    override void save(Product product) {
        super.save(product);
        flush();
    }

    private void flush() {
        import std.file : mkdirRecurse, rename, write;
        import std.json : JSONValue;
        import std.path : dirName;
        JSONValue[] items;
        foreach (r; records) items ~= ProductMapper.toJson(r);
        mkdirRecurse(dirName(path));
        auto temp = path ~ ".tmp";
        write(temp, JSONValue(items).toPrettyString);
        rename(temp, path);
    }
}

unittest {
    import std.file : tempDir, remove, exists;
    import std.path : buildPath;
    import uim.inventory.domain.types : Sku, Money;
    auto file = buildPath(tempDir, "inventory-repo-test.json");
    scope(exit) if (exists(file)) remove(file);
    auto repo = new FileProductRepository(file);
    repo.save(new Product(repo.nextId(), Sku("ZZZ-1"), "Zeta", Money(5), 1, 0));
    auto reopened = new FileProductRepository(file);
    assert(reopened.all().length == 1 && reopened.existsSku("ZZZ-1"));
    assert(reopened.nextId() == "2");
}
