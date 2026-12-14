module app;
import vibe.webview;
import vibe.vibe;
import vibe.http.router : URLRouter;

URLRouter createRouter() {
    auto router = new URLRouter;
    router.get("/", (req, res) {
        res.writeBody(`<!doctype html><meta charset="utf-8"><link rel="stylesheet" href="/style.css">
<h1>Protected REST desktop</h1><p>Session-authenticated API, no native browser bindings.</p>
<button id="load">Load products</button><button id="denied">Test missing token</button><pre id="result"></pre>
<script src="/app.js" defer></script>`, "text/html; charset=utf-8");
    });
    router.get("/style.css", (req, res) {
        res.writeBody("body{font:18px system-ui;margin:36px}button{padding:10px;margin-right:8px}pre{white-space:pre-wrap}", "text/css");
    });
    router.get("/app.js", (req, res) {
        res.writeBody(`const token=location.hash.slice(1);
history.replaceState(null,"","/");
const out=document.getElementById("result");
async function load(auth){
 try{
 const response=await fetch("/api/products",{headers:auth?{"X-Desktop-Token":token}:{}});
 out.textContent=response.status+" "+(response.ok?JSON.stringify(await response.json(),null,2):"Request denied");
 }catch(e){out.textContent=String(e)}
}
document.getElementById("load").onclick=()=>load(true);
document.getElementById("denied").onclick=()=>load(false);
`, "application/javascript; charset=utf-8");
    });
    router.get("/api/products", (req, res) {
        res.writeBody(`[{"id":"P-100","name":"Notebook","stock":12},{"id":"P-200","name":"Monitor","stock":8}]`, "application/json");
    });
    return router;
}

void main() {
    DesktopSettings settings;
    settings.title = "Protected REST";
    settings.port = 18768;
    settings.protectedMode = true;
    auto app = new DesktopApplication(settings, &createRouter);
    app.run();
}
