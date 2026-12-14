module app;
import vibe.webview;
import vibe.vibe;
import vibe.http.router : URLRouter;
import std.json : JSONValue;
URLRouter createRouter() {
    string[string] states = ["T-100":"planned","T-200":"planned"];
    auto router = new URLRouter;
    router.get("/", (req,res) {res.writeBody(import("index.html"),"text/html; charset=utf-8");});
    router.get("/app.js", (req,res) {res.writeBody(import("app.js"),"application/javascript");});
    router.get("/style.css", (req,res) {res.writeBody(import("style.css"),"text/css");});
    router.get("/api/transports",(req,res) {res.writeBody(JSONValue(states).toString(),"application/json");});
    router.post("/api/advance",(HTTPServerRequest req, HTTPServerResponse res) {
        auto id = req.form["id"];
        auto state = id in states;
        if (!state || *state == "completed") {res.statusCode=409;res.writeBody("Invalid transition","text/plain");return;}
        *state = *state == "planned" ? "in transit" : "completed";
        res.writeBody("Updated","text/plain");
    });
    return router;
}
void main() { DesktopSettings s; s.title="Transport management";s.port=18771;(new DesktopApplication(s,&createRouter)).run(); }
