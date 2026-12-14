module app;
import vibe.webview : WebView;
import vibe.webview.dispatcher;
import core.thread : Thread;
import std.json : JSONValue;
import std.conv : to;

void main() {
    auto view = new WebView;
    scope(exit) view.close();
    auto dispatcher = new GuiDispatcher(8);
    scope(exit) dispatcher.close();
    view.title("GUI dispatcher");
    view.size(640, 420);
    size_t completed;
    // Demonstrate handoff before the event loop starts; no GUI access on worker.
    auto worker = new Thread({
        foreach (i; 0 .. 3)
            if (!dispatcher.post({ ++completed; }))
                throw new Exception("Queue unexpectedly full");
    });
    worker.start();
    worker.join();
    // Manual pump, invoked only by a trusted local GUI binding.
    view.bind("processJobs", (JSONValue args) {
        dispatcher.pump(1);
        return JSONValue(completed.to!string);
    });
    view.html(`<!doctype html><meta charset="utf-8"><style>body{font:18px system-ui;margin:36px}button{padding:12px}</style>
<h1>GUI dispatcher</h1><p>Three jobs queued by a worker before startup.</p>
<button id="pump">Process one job</button><p id="result">Completed: 0 / 3</p>
<script>document.getElementById("pump").onclick=async()=>{
document.getElementById("result").textContent="Completed: "+await processJobs()+" / 3";
};</script>`);
    view.run();
}
