module app;
import vibe.webview;
import vibe.vibe;
import vibe.http.router : URLRouter;
import domain.product;
import application.catalog;
import adapters.sqlite;
import std.json : JSONValue;
import std.conv : to, ConvException;
import std.file : readText;

URLRouter createRouter() {
    auto css=readText("node_modules/@tabler/core/dist/css/tabler.min.css");
    auto repository=new SqliteProducts("neko-desktop.sqlite3");
    auto catalog=new Catalog(repository);
    auto router=new URLRouter;
    router.get("/",(req,res){res.writeBody(import("index.html"),"text/html; charset=utf-8");});
    router.get("/app.js",(req,res){res.writeBody(import("app.js"),"application/javascript");});
    router.get("/style.css",(req,res){res.writeBody(css,"text/css");});
    router.get("/api/products",(HTTPServerRequest req, HTTPServerResponse res){
        JSONValue[] rows;
        foreach(p;catalog.list()) rows~=JSONValue(["id":JSONValue(p.id.to!string),"number":JSONValue(p.number),"name":JSONValue(p.name),"stock":JSONValue(p.stock)]);
        res.writeBody(JSONValue(rows).toString(),"application/json");
    });
    router.post("/api/save",(HTTPServerRequest req,HTTPServerResponse res){
        try {
            auto p=Product(req.form["id"].to!long,req.form["number"],req.form["name"],req.form["stock"].to!long);
            if(p.id==0) { catalog.create(p); res.statusCode=201; }
            else if(!catalog.update(p)) res.statusCode=404;
            res.writeBody(res.statusCode==404?"Not found":"Saved","text/plain");
        } catch(DuplicateProduct) { res.statusCode=409;res.writeBody("Duplicate product number","text/plain"); }
          catch(InvalidProduct) { res.statusCode=400;res.writeBody("Invalid product","text/plain"); }
          catch(ConvException) { res.statusCode=400;res.writeBody("Invalid number","text/plain"); }
          catch(Exception) { res.statusCode=500;res.writeBody("Save failed","text/plain"); }
    });
    router.post("/api/delete",(HTTPServerRequest req,HTTPServerResponse res){
        try {
            if(!catalog.remove(req.form["id"].to!long))res.statusCode=404;
            res.writeBody(res.statusCode==404?"Not found":"Deleted","text/plain");
        } catch(Exception) {res.statusCode=400;res.writeBody("Delete failed","text/plain");}
    });
    return router;
}

void main() {
    DesktopSettings s;
    s.title="Neko Desktop Reference";
    s.port=18775;
    s.protectedMode=true;
    (new DesktopApplication(s,&createRouter)).run();
}
