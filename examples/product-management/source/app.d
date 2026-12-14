module app;
import vibe.webview;
import vibe.vibe;
import vibe.http.router : URLRouter;
import std.json : JSONValue, parseJSON;
import std.conv : to;

URLRouter createRouter() {
    string[uint] products = [1u:"Notebook",2u:"Monitor"];
    uint nextId = 3;
    auto router = new URLRouter;
    router.get("/", (req,res) { res.writeBody(import("index.html"),"text/html; charset=utf-8"); });
    router.get("/app.js", (req,res) { res.writeBody(import("app.js"),"application/javascript"); });
    router.get("/style.css", (req,res) { res.writeBody(import("style.css"),"text/css"); });
    router.get("/api/products", (req,res) {
        JSONValue[] rows;
        foreach(id,name; products) rows ~= JSONValue(["id":JSONValue(id),"name":JSONValue(name)]);
        res.writeBody(JSONValue(rows).toString(),"application/json");
    });
    router.post("/api/products", (HTTPServerRequest req, HTTPServerResponse res) {
        try {
            auto name = req.form["name"];
            if (!name.length || name.length > 200) throw new Exception("Invalid name");
            products[nextId++] = name;
            res.statusCode = 201; res.writeBody("Created","text/plain");
        } catch(Exception) { res.statusCode = 400; res.writeBody("Invalid product","text/plain"); }
    });
    router.post("/api/update", (HTTPServerRequest req, HTTPServerResponse res) {
        try {
            auto id = req.form["id"].to!uint;
            auto name = req.form["name"];
            if (!(id in products) || !name.length || name.length > 200) throw new Exception("Invalid product");
            products[id] = name; res.writeBody("Updated","text/plain");
        } catch(Exception) { res.statusCode = 400; res.writeBody("Invalid product","text/plain"); }
    });
    router.post("/api/delete", (HTTPServerRequest req, HTTPServerResponse res) {
        try {
            auto id = req.form["id"].to!uint;
            if (!products.remove(id)) { res.statusCode = 404; }
            res.writeBody("Delete completed","text/plain");
        } catch(Exception) { res.statusCode = 400; res.writeBody("Invalid id","text/plain"); }
    });
    return router;
}
void main() {
    DesktopSettings s; s.title = "Product management"; s.port = 18770;
    (new DesktopApplication(s,&createRouter)).run();
}
