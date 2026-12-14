module app;
import vibe.webview;
import vibe.vibe;
import vibe.http.router : URLRouter;
import vibe.http.websockets : WebSocket, handleWebSockets;

void echo(scope WebSocket socket) @safe nothrow {
    try {
        auto message = socket.receiveText();
        socket.send("Server received: " ~ message);
    } catch (Exception e) {
        logWarn("WebSocket echo failed: %s", e.msg);
    }
}
URLRouter createRouter() {
    auto router=new URLRouter;
    router.get("/",(req,res){res.writeBody(import("index.html"),"text/html; charset=utf-8");});
    router.get("/live",handleWebSockets(&echo));
    return router;
}
void main() {
    DesktopSettings s; s.title="WebSocket monitor";s.port=18772;s.protectedMode=false;
    (new DesktopApplication(s,&createRouter)).run();
}
