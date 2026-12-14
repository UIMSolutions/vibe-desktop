module app;
import vibe.webview;
import vibe.vibe;
import vibe.http.router : URLRouter;
import std.file : readText;
URLRouter createRouter(){
    // Read a locally installed, pinned Tabler stylesheet once at startup.
    auto css=readText("node_modules/@tabler/core/dist/css/tabler.min.css");
    auto router=new URLRouter;
    router.get("/",(req,res){res.writeBody(import("index.html"),"text/html; charset=utf-8");});
    router.get("/style.css",(req,res){res.writeBody(css,"text/css");});
    router.get("/app.js",(req,res){res.writeBody(import("app.js"),"application/javascript");});
    router.get("/api/metrics",(req,res){res.writeBody(`{"products":128,"orders":24,"transports":7}`,"application/json");});
    return router;
}
void main(){DesktopSettings s;s.title="Tabler business dashboard";s.port=18774;(new DesktopApplication(s,&createRouter)).run();}
