module vibe.webview;
import vibe.webview.native;
import vibe.webview.queue;
import vibe.webview.security;
import vibe.http.router : URLRouter;
import std.file : readText;
public alias AsyncHandler = JSONValue function(JSONValue);
private struct AsyncRequest { string id; string args; AsyncHandler handler; }
import core.thread : Thread;
import core.atomic : atomicLoad, atomicStore;
import core.time : msecs;
import core.sync.semaphore : Semaphore;
import std.string : toStringz, fromStringz;
import std.json : JSONValue, JSONType, parseJSON;
import std.conv : to;
import vibe.vibe : HTTPServerSettings, HTTPServerRequest, HTTPServerResponse, listenHTTP, runEventLoop, exitEventLoop, setTimer;

private void check(int result) {
    if (result != 0) throw new Exception("Webview error: " ~ result.to!string);
}

// All methods except native dispatch/terminate must be called on GUI thread.
final class WebView {
    private Handle handle;
    private Mailbox!AsyncRequest requests;
    private Thread owner;
    private void checkOwner() { if (Thread.getThis() !is owner) throw new Exception("GUI thread required"); }
    private alias Handler = JSONValue delegate(JSONValue);
    private final class Binding { Handler handler; AsyncHandler asyncHandler; Handle view; Mailbox!AsyncRequest requests; }
    private Binding[string] bindings;
    this(bool debugMode = false) {
        owner = Thread.getThis();
        handle = webview_create(debugMode ? 1 : 0, null);
        if (!handle) throw new Exception("Cannot create webview");
    }
    void close() { checkOwner(); if (handle) { check(webview_destroy(handle)); handle = null; bindings = null; } }
    void title(string value) { checkOwner(); check(webview_set_title(handle, value.toStringz)); }
    void size(int width, int height) {
        checkOwner();
        if (width <= 0 || height <= 0) throw new Exception("Invalid window dimensions");
        auto rc = webview_set_size(handle, width, height, WEBVIEW_HINT_NONE);
        if (rc != 0) throw new Exception("webview_set_size failed: " ~ rc.to!string);
    }
    void navigate(string url) { checkOwner(); check(webview_navigate(handle, url.toStringz)); }
    void html(string value) { checkOwner(); check(webview_set_html(handle, value.toStringz)); }
    void eval(string js) { checkOwner(); check(webview_eval(handle, js.toStringz)); }
    void run() { checkOwner(); check(webview_run(handle)); }
    /// Leave the GUI event loop without destroying the native handle.
    void terminate() { checkOwner(); check(webview_terminate(handle)); }
    void bind(string name, Handler handler) {
        checkOwner();
        if (name in bindings) throw new Exception("Duplicate binding");
        auto b = new Binding; b.handler = handler; b.view = handle;
        check(webview_bind(handle, name.toStringz, &bridge, cast(void*) b));
        bindings[name] = b;
    }
    void bindAsync(string name, AsyncHandler handler) {
        checkOwner();
        if (requests is null) throw new Exception("Async bindings require runDesktop");
        if (handler is null || name in bindings) throw new Exception("Invalid binding");
        auto b = new Binding;
        b.asyncHandler = handler;
        b.view = handle;
        b.requests = requests;
        check(webview_bind(handle, name.toStringz, &bridge, cast(void*) b));
        bindings[name] = b;
    }
    private static extern(C) void bridge(const(char)* id, const(char)* args, void* context) nothrow {
        auto b = cast(Binding) context;
        try {
            if (b.asyncHandler !is null) {
                if (!b.requests.push(AsyncRequest(id.fromStringz.idup, args.fromStringz.idup, b.asyncHandler)))
                    webview_return(b.view, id, 1, "\"Backend queue unavailable\"".ptr);
                return;
            }
            auto result = b.handler(parseJSON(args.fromStringz.idup));
            webview_return(b.view, id, 0, result.toString.toStringz);
        } catch (Throwable) {
            webview_return(b.view, id, 1, "\"Native operation failed\"".ptr);
        }
    }
}

// Invoke on the process main thread. Backend setup and handlers belong to worker.
void runDesktop(string title, ushort port,
    void function(HTTPServerRequest, HTTPServerResponse) handler,
    void delegate(WebView) configure = null, bool debugMode = false) {
    DesktopSettings settings;
    settings.title = title;
    settings.port = port;
    settings.width = 1024;
    settings.height = 768;
    settings.debugMode = debugMode;
    settings.protectedMode = false;
    runDesktopImpl(settings, handler, null, configure);
}

private void runDesktopImpl(DesktopSettings options,
    void function(HTTPServerRequest, HTTPServerResponse) handler,
    RouterFactory factory, void delegate(WebView) configure) {
    options.validate();
    auto token = options.protectedMode ? newSessionToken() : "";
    auto policy = RequestPolicy("127.0.0.1:" ~ options.port.to!string, token);
    auto view = new WebView(options.debugMode);
    scope(exit) view.close();
    if (options.protectedMode) {
        version (linux) {
            check(vibe_webview_restrict_navigation(view.handle, options.port));
            if (options.allowCamera) check(vibe_webview_enable_camera(view.handle, options.port));
        } else {
            throw new Exception("Native navigation policy unavailable");
        }
    }
    auto requests = new Mailbox!AsyncRequest;
    view.requests = requests;
    auto nativeHandle = view.handle;
    shared bool stop = false;
    auto ready = new Semaphore;
    string startupError;
    auto worker = new Thread({
        bool signaled = false;
        try {
            auto settings = new HTTPServerSettings;
            settings.port = options.port;
            settings.bindAddresses = ["127.0.0.1"];
            auto router = factory is null ? null : factory();
            if (factory !is null && router is null) throw new Exception("Router factory returned null");
            auto listener = options.protectedMode
                ? listenHTTP(settings, (HTTPServerRequest req, HTTPServerResponse res) {
                    res.headers["Content-Security-Policy"] = desktopCsp;
                    res.headers["Cache-Control"] = "no-store";
                    res.headers["Referrer-Policy"] = "no-referrer";
                    res.headers["X-Content-Type-Options"] = "nosniff";
                    res.headers["X-Frame-Options"] = "DENY";
                    auto status = policy.validate(req.headers.get("Host", ""),
                        req.headers.get("Origin", ""), req.method.to!string,
                        req.headers.get("X-Desktop-Token", ""),
                        req.headers.get("Upgrade", ""), req.path.to!string);
                    if (status != 200) {
                        res.statusCode = status;
                        res.writeBody("Request denied", "text/plain");
                        return;
                    }
                    router.handleRequest(req, res);
                })
                : (factory is null ? listenHTTP(settings, handler) : listenHTTP(settings, router));
            scope(exit) listener.stopListening();
            auto timer = setTimer(20.msecs, {
                if (atomicLoad(stop)) { exitEventLoop(false); return; }
                foreach (job; requests.drain()) {
                    if (atomicLoad(stop)) break;
                    try {
                        auto result = job.handler(parseJSON(job.args));
                        webview_return(nativeHandle, job.id.toStringz, 0, result.toString.toStringz);
                    } catch (Exception) {
                        webview_return(nativeHandle, job.id.toStringz, 1, "\"Native operation failed\"".ptr);
                    }
                }
            }, true);
            ready.notify();
            signaled = true;
            runEventLoop();
        } catch (Exception e) {
            if (!signaled) { startupError = e.msg.idup; ready.notify(); }
        }
    });
    worker.start();
    scope(exit) { requests.close(); atomicStore(stop, true); worker.join(); }
    ready.wait();
    if (startupError.length) throw new Exception(startupError);
    view.title(options.title);
    view.size(options.width, options.height);
    if (configure) configure(view);
    view.navigate(policy.origin() ~ "/" ~ (options.protectedMode ? "#" ~ token : ""));
    view.run();
}

/// Configuration for a local desktop application.
struct DesktopSettings {
    string title = "Desktop Application";
    int width = 1280;
    int height = 800;
    ushort port = 18765;
    bool debugMode = false;
    bool protectedMode = true;
    bool allowCamera = false;

    void validate() const {
        if (!title.length || width <= 0 || height <= 0 || port == 0)
            throw new Exception("Invalid desktop settings");
        if (allowCamera && !protectedMode) throw new Exception("Camera requires protected mode");
        if (protectedMode && debugMode) throw new Exception("Debugging forbidden in protected mode");
    }

    static DesktopSettings fromFile(string path) {
        auto data = parseJSON(readText(path));
        DesktopSettings result;
        if ("title" in data.object) result.title = data["title"].str;
        if ("width" in data.object) result.width = data["width"].integer.to!int;
        if ("height" in data.object) result.height = data["height"].integer.to!int;
        if ("port" in data.object) result.port = data["port"].integer.to!ushort;
        if ("debugMode" in data.object) {
            auto kind = data["debugMode"].type;
            if (kind != JSONType.true_ && kind != JSONType.false_)
                throw new Exception("debugMode must be boolean");
            result.debugMode = kind == JSONType.true_;
        }
        if ("protectedMode" in data.object) {
            auto kind = data["protectedMode"].type;
            if (kind != JSONType.true_ && kind != JSONType.false_)
                throw new Exception("protectedMode must be boolean");
            result.protectedMode = kind == JSONType.true_;
        }
        if ("allowCamera" in data.object) {
            auto kind = data["allowCamera"].type;
            if (kind != JSONType.true_ && kind != JSONType.false_)
                throw new Exception("allowCamera must be boolean");
            result.allowCamera = kind == JSONType.true_;
        }
        result.validate();
        return result;
    }
}

/// Called on the backend thread; construct all router state there.
alias RouterFactory = URLRouter function();

/// Configure bindings on the GUI thread before navigation.
final class DesktopApplication {
    private DesktopSettings options;
    private RouterFactory factory;
    private void delegate(WebView)[] bindings;
    private bool started;

    this(DesktopSettings options, RouterFactory factory) {
        options.validate();
        if (factory is null) throw new Exception("Router factory required");
        this.options = options;
        this.factory = factory;
    }
    void bind(string name, JSONValue delegate(JSONValue) handler) {
        if (options.protectedMode || started || handler is null) throw new Exception("Invalid binding registration");
        bindings ~= (WebView view) { view.bind(name, handler); };
    }
    void bindAsync(string name, AsyncHandler handler) {
        if (options.protectedMode || started || handler is null) throw new Exception("Invalid binding registration");
        bindings ~= (WebView view) { view.bindAsync(name, handler); };
    }
    void run(void delegate(WebView) configure = null) {
        if (started) throw new Exception("DesktopApplication is single-use");
        if (options.protectedMode && configure !is null)
            throw new Exception("GUI configure hook forbidden in protected mode");
        started = true;
        runDesktopImpl(options, null, factory, (WebView view) {
            foreach (registration; bindings) registration(view);
            if (configure !is null) configure(view);
        });
    }
}

unittest {
    DesktopSettings settings;
    settings.validate();
    settings.port = 0;
    bool rejected;
    try { settings.validate(); } catch (Exception) { rejected = true; }
    assert(rejected);
}

version (linux) unittest {
    import std.exception : assertThrown;
    DesktopSettings settings;
    assert(!settings.allowCamera);
    settings.allowCamera = true;
    settings.validate();
    settings.protectedMode = false;
    assertThrown(settings.validate());
}
