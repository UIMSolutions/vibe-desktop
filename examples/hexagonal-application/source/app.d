module app;
import vibe.webview;
import vibe.vibe;
import vibe.http.router : URLRouter;
import domain.task;
import application.tasks;
import adapters.memory;
import std.json : JSONValue;
URLRouter createRouter() {
    auto service=new TaskService(new MemoryTaskRepository);
    auto router=new URLRouter;
    router.get("/",(req,res){res.writeBody(import("index.html"),"text/html; charset=utf-8");});
    router.get("/app.js",(req,res){res.writeBody(import("app.js"),"application/javascript");});
    router.get("/style.css",(req,res){res.writeBody(import("style.css"),"text/css");});
    router.get("/api/tasks",(HTTPServerRequest req, HTTPServerResponse res){
        JSONValue[] items;
        foreach(task;service.list()) items~=JSONValue(["id":JSONValue(task.id),"title":JSONValue(task.title)]);
        res.writeBody(JSONValue(items).toString(),"application/json");
    });
    router.post("/api/tasks",(HTTPServerRequest req,HTTPServerResponse res){
        try{service.create(req.form["title"]);res.statusCode=201;res.writeBody("Created","text/plain");}
        catch(Exception){res.statusCode=400;res.writeBody("Invalid task","text/plain");}
    });
    return router;
}
void main(){DesktopSettings s;s.title="Hexagonal tasks";s.port=18773;(new DesktopApplication(s,&createRouter)).run();}
