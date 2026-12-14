module adapters.sqlite;
import domain.product;
import std.string : toStringz, fromStringz;

private extern(C) nothrow @nogc {
    int sqlite3_open(const(char)*, void**);
    int sqlite3_close(void*);
    int sqlite3_exec(void*,const(char)*,void*,void*,char**);
    int sqlite3_prepare_v2(void*,const(char)*,int,void**,const(char)**);
    int sqlite3_bind_text(void*,int,const(char)*,int,void*);
    int sqlite3_bind_int64(void*,int,long);
    int sqlite3_step(void*);
    long sqlite3_column_int64(void*,int);
    const(ubyte)* sqlite3_column_text(void*,int);
    int sqlite3_finalize(void*);
    int sqlite3_changes(void*);
}

final class DuplicateProduct : Exception {
    this() { super("Product number already exists"); }
}

private void check(int rc) {
    if (rc != 0) throw new Exception("SQLite operation failed");
}

final class SqliteProducts : ProductRepository {
    private void* db;
    this(string path) {
        auto rc = sqlite3_open(path.toStringz, &db);
        scope(failure) close();
        check(rc);
        check(sqlite3_exec(db, "CREATE TABLE IF NOT EXISTS product(id INTEGER PRIMARY KEY, number TEXT NOT NULL UNIQUE, name TEXT NOT NULL, stock INTEGER NOT NULL CHECK(stock>=0));", null,null,null));
    }
    void close() {
        if (db) { check(sqlite3_close(db)); db = null; }
    }
    private void* prepare(string sql) {
        if (!db) throw new Exception("Repository closed");
        void* stmt;
        check(sqlite3_prepare_v2(db, sql.toStringz, -1, &stmt, null));
        return stmt;
    }
    private static void bindText(void* stmt, int index, string value) {
        // SQLITE_TRANSIENT copies text before the D buffer can be collected.
        check(sqlite3_bind_text(stmt,index,value.toStringz,cast(int)value.length,cast(void*)(-1)));
    }
    private static string text(void* stmt,int index) {
        auto value = sqlite3_column_text(stmt,index);
        return value ? (cast(const(char)*)value).fromStringz.idup : "";
    }
    private static void finish(void* stmt) {
        auto rc = sqlite3_step(stmt);
        if (rc == 19) throw new DuplicateProduct;
        if (rc != 101) throw new Exception("SQLite write failed");
    }
    Product[] list() {
        auto stmt = prepare("SELECT id,number,name,stock FROM product ORDER BY number");
        scope(exit) sqlite3_finalize(stmt);
        Product[] products;
        int rc;
        while ((rc=sqlite3_step(stmt)) == 100)
            products ~= Product(sqlite3_column_int64(stmt,0),text(stmt,1),text(stmt,2),sqlite3_column_int64(stmt,3));
        if (rc != 101) throw new Exception("SQLite read failed");
        return products;
    }
    void add(Product product) {
        auto stmt=prepare("INSERT INTO product(number,name,stock) VALUES(?,?,?)");
        scope(exit) sqlite3_finalize(stmt);
        bindText(stmt,1,product.number); bindText(stmt,2,product.name);
        check(sqlite3_bind_int64(stmt,3,product.stock)); finish(stmt);
    }
    bool update(Product product) {
        auto stmt=prepare("UPDATE product SET number=?,name=?,stock=? WHERE id=?");
        scope(exit) sqlite3_finalize(stmt);
        bindText(stmt,1,product.number); bindText(stmt,2,product.name);
        check(sqlite3_bind_int64(stmt,3,product.stock));
        check(sqlite3_bind_int64(stmt,4,product.id)); finish(stmt);
        return sqlite3_changes(db) != 0;
    }
    bool remove(long id) {
        auto stmt=prepare("DELETE FROM product WHERE id=?");
        scope(exit) sqlite3_finalize(stmt);
        check(sqlite3_bind_int64(stmt,1,id)); finish(stmt);
        return sqlite3_changes(db) != 0;
    }
}

unittest {
    import application.catalog;
    import std.exception : assertThrown;
    auto repo=new SqliteProducts(":memory:");
    scope(exit) repo.close();
    auto catalog=new Catalog(repo);
    catalog.create(Product(0,"P-100","Notebook",12));
    auto p=catalog.list()[0];
    assert(p.stock==12);
    assertThrown!DuplicateProduct(catalog.create(Product(0,"P-100","Duplicate",0)));
    p.stock=8;
    assert(catalog.update(p));
    assert(catalog.list()[0].stock==8);
    assert(catalog.remove(p.id));
    assert(catalog.list().length==0);
}
