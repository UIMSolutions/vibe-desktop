module app;
import vibe.webview;
import vibe.webview.resources;
import vibe.vibe;
import vibe.http.router : URLRouter;
URLRouter createRouter(){
    enum css = import("tabler.min.css");
    auto router=new URLRouter;
    auto resources = new ResourceRegistry;
    resources.addText("/", import("index.html"));
    resources.addText("/app.js", import("app.js"));
    resources.addText("/style.css", css);
    mountResources(router, resources);
    router.get("/api/metrics",(req,res){res.writeBody(`{"products":128,"orders":24,"transports":7}`,"application/json");});
    return router;
}
void main(){DesktopSettings s;s.title="Tabler business dashboard";s.port=18774;(new DesktopApplication(s,&createRouter)).run();}
