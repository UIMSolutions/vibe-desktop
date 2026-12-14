module application.catalog;
import domain.product;

final class Catalog {
    private ProductRepository repository;
    this(ProductRepository repository) {
        if (repository is null) throw new Exception("Repository required");
        this.repository = repository;
    }
    Product[] list() { return repository.list(); }
    void create(Product product) {
        product.id = 0;
        repository.add(validated(product));
    }
    bool update(Product product) {
        if (product.id <= 0) throw new InvalidProduct("Invalid ID");
        return repository.update(validated(product));
    }
    bool remove(long id) {
        if (id <= 0) throw new InvalidProduct("Invalid ID");
        return repository.remove(id);
    }
}
