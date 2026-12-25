module vibe.webview;
import vibe.webview.native;
import vibe.webview.capabilities : DesktopCapabilities, DesktopCapability;
import vibe.webview.queue;
import vibe.webview.security;
public import vibe.webview.i18n;
import vibe.http.router : URLRouter;
import std.file : readText;
public alias AsyncHandler = JSONValue function(JSONValue);
/// Optional shutdown-aware handler. It must cooperate by checking the token.
public alias CancellableAsyncHandler = JSONValue function(JSONValue, BackendCancellationToken);
private struct AsyncRequest {
    string id;
    string args;
    AsyncHandler handler;
    CancellableAsyncHandler cancellableHandler;
}
import core.thread : Thread;
import core.atomic : atomicLoad, atomicStore;
import core.time : msecs;
import core.sync.semaphore : Semaphore;
import std.string : toStringz, fromStringz;
import std.json : JSONValue, JSONType, parseJSON;
import std.conv : to;
import vibe.vibe : HTTPServerSettings, HTTPServerRequest, HTTPServerResponse, listenHTTP, runEventLoop, exitEventLoop, setTimer;

/// Read-only, application-scoped shutdown signal for backend handlers.
/// The application owns the token; handlers cannot request cancellation.
final class BackendCancellationToken {
    private shared bool requested;
    private this() {}
    @property bool isCancellationRequested() {
        return atomicLoad(requested);
    }
    private void requestCancellation() {
        atomicStore(requested, true);
    }
}

private void check(int result) {
    if (result != 0) throw new Exception("Webview error: " ~ result.to!string);
}

// All public methods must be called on the GUI owner thread.
final class WebView {
    private Handle handle;
    private Mailbox!AsyncRequest requests;
    private Thread owner;
    private bool managed;
    private bool running;
    private void checkOwner() { if (Thread.getThis() !is owner) throw new Exception("GUI thread required"); }
    private void checkOpen() {
        checkOwner();
        if (!handle) throw new Exception("WebView is closed");
    }

    private void validateBinding(string name) {
        checkOpen();
        import std.algorithm.searching : canFind;
        if (!name.length || name.canFind('\0') || name in bindings)
            throw new Exception("Invalid or duplicate binding name");
    }

    private alias Handler = JSONValue delegate(JSONValue);
    private final class Binding {
        Handler handler;
        AsyncHandler asyncHandler;
        CancellableAsyncHandler cancellableHandler;
        Handle view;
        Mailbox!AsyncRequest requests;
    }
    private Binding[string] bindings;
    this(bool debugMode = false) {
        owner = Thread.getThis();
        handle = webview_create(debugMode ? 1 : 0, null);
        if (!handle) throw new Exception("Cannot create webview");
    }
    /// Destroy a standalone WebView after its event loop has returned.
    /// DesktopApplication owns its WebView; use terminate() to stop that loop.
    void close() {
        checkOwner();
        if (managed || running)
            throw new Exception("Cannot close a managed or running WebView; use terminate()");
        if (handle) {
            check(webview_destroy(handle));
            handle = null;
            bindings = null;
            requests = null;
        }
    }
    void title(string value) { checkOpen(); check(webview_set_title(handle, value.toStringz)); }
    void size(int width, int height) {
        checkOpen();
        if (width <= 0 || height <= 0) throw new Exception("Invalid window dimensions");
        auto rc = webview_set_size(handle, width, height, WEBVIEW_HINT_NONE);
        if (rc != 0) throw new Exception("webview_set_size failed: " ~ rc.to!string);
    }
    void navigate(string url) { checkOpen(); check(webview_navigate(handle, url.toStringz)); }
    void html(string value) { checkOpen(); check(webview_set_html(handle, value.toStringz)); }
    void eval(string js) { checkOpen(); check(webview_eval(handle, js.toStringz)); }
    private void runLoop() {
        checkOpen();
        if (running) throw new Exception("WebView event loop is already running");
        running = true;
        scope(exit) running = false;
        check(webview_run(handle));
    }

    /// Run a standalone WebView; DesktopApplication owns its own event loop.
    void run() {
        checkOpen();
        if (managed) throw new Exception("DesktopApplication owns the WebView event loop");
        runLoop();
    }
    /// Leave the GUI event loop without destroying the native handle.
    void terminate() { checkOpen(); check(webview_terminate(handle)); }
    void bind(string name, Handler handler) {
        validateBinding(name);
        if (handler is null) throw new Exception("Binding handler required");
        auto b = new Binding; b.handler = handler; b.view = handle;
        check(webview_bind(handle, name.toStringz, &bridge, cast(void*) b));
        bindings[name] = b;
    }
    void bindAsync(string name, AsyncHandler handler) {
        registerAsync(name, handler, null);
    }

    /// Register a handler that receives the application shutdown signal.
    void bindCancellableAsync(string name, CancellableAsyncHandler handler) {
        registerAsync(name, null, handler);
    }

    private void registerAsync(string name, AsyncHandler handler, CancellableAsyncHandler cancellableHandler) {
        validateBinding(name);
        if (requests is null) throw new Exception("Async bindings require runDesktop");
        if (handler is null && cancellableHandler is null) throw new Exception("Binding handler required");
        auto b = new Binding;
        b.asyncHandler = handler;
        b.cancellableHandler = cancellableHandler;
        b.view = handle;
        b.requests = requests;
        check(webview_bind(handle, name.toStringz, &bridge, cast(void*) b));
        bindings[name] = b;
    }
    private static extern(C) void bridge(const(char)* id, const(char)* args, void* context) nothrow {
        auto b = cast(Binding) context;
        try {
            if (b.asyncHandler !is null || b.cancellableHandler !is null) {
                if (!b.requests.push(AsyncRequest(id.fromStringz.idup, args.fromStringz.idup, b.asyncHandler, b.cancellableHandler)))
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

// Dispatch this callback to the GUI thread; some native implementations
// require terminate to execute on the thread that owns the event loop.
private extern(C) void terminateOnGui(Handle handle, void* context) nothrow {
    webview_terminate(handle);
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
    RouterFactory factory, void delegate(WebView) configure, bool localPdfDownloads = false) {
    options.validate();
    if (handler is null && factory is null) throw new Exception("HTTP handler or router factory required");
    auto token = options.protectedMode ? newSessionToken() : "";
    auto policy = RequestPolicy("127.0.0.1:" ~ options.port.to!string, token);
    auto deniedText = new DesktopTranslations().translate("desktop.request.denied", options.language);
    auto view = new WebView(options.debugMode);
    view.managed = true;
    // Registered before backend cleanup: scope guards execute in reverse order.
    scope(exit) { view.managed = false; view.close(); }
    if (options.protectedMode) {
        version (linux) {
            check(vibe_webview_restrict_navigation(view.handle, options.port));
            check(vibe_webview_configure_pdf_downloads(view.handle, options.port, localPdfDownloads ? 1 : 0));
        } else {
            throw new Exception("Native navigation policy unavailable");
        }
    }
    auto requests = new Mailbox!AsyncRequest(options.backendQueueCapacity);
    view.requests = requests;
    auto nativeHandle = view.handle;
    auto cancellation = new BackendCancellationToken;
    auto ready = new Semaphore;
    string startupError;
    string runtimeError; // Written by the worker, read only after join.
    shared bool backendFailed = false;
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
                        req.headers.get("Upgrade", ""), req.requestPath.toString());
                    if (status != 200) {
                        res.statusCode = status;
                        res.writeBody(deniedText, "text/plain; charset=UTF-8");
                        return;
                    }
                    router.handleRequest(req, res);
                })
                : (factory is null ? listenHTTP(settings, handler) : listenHTTP(settings, router));
            scope(exit) listener.stopListening();
            bool processing;
            auto timer = setTimer(options.backendPollIntervalMs.msecs, {
                // A cooperative handler may yield to another timer invocation.
                // Never overlap batches or end the loop during a running handler.
                if (processing) return;
                if (cancellation.isCancellationRequested) { exitEventLoop(false); return; }
                processing = true;
                scope(exit) processing = false;
                foreach (job; requests.drain(options.backendBatchSize)) {
                    if (cancellation.isCancellationRequested) break;
                    try {
                        auto args = parseJSON(job.args);
                        auto result = job.cancellableHandler is null
                            ? job.handler(args) : job.cancellableHandler(args, cancellation);
                        if (!cancellation.isCancellationRequested)
                            webview_return(nativeHandle, job.id.toStringz, 0, result.toString.toStringz);
                    } catch (Exception) {
                        if (!cancellation.isCancellationRequested)
                            webview_return(nativeHandle, job.id.toStringz, 1, "\"Native operation failed\"".ptr);
                    }
                }
            }, true);
            ready.notify();
            signaled = true;
            runEventLoop();
            if (!cancellation.isCancellationRequested) runtimeError = "Backend event loop exited unexpectedly";
        } catch (Exception e) {
            if (!signaled) {
                startupError = e.msg.length ? e.msg.idup : "Backend startup failed";
                ready.notify();
            } else {
                runtimeError = e.msg.length ? e.msg.idup : "Backend event loop failed";
            }
        }
        if (runtimeError.length) {
            requests.close();
            atomicStore(backendFailed, true);
            // The GUI is still alive until worker.join() returns.
            // If shutdown is already requested, no GUI dispatch is needed.
            if (!cancellation.isCancellationRequested) {
                auto status = webview_dispatch(nativeHandle, &terminateOnGui, null);
                if (status != 0)
                    runtimeError ~= " (GUI termination dispatch failed: " ~ status.to!string ~ ")";
            }
        }
    });
    worker.start();
    bool joined;
    void stopAndJoin() {
        cancellation.requestCancellation();
        requests.close();
        worker.join();
        joined = true;
    }
    scope(exit) if (!joined) stopAndJoin();
    ready.wait();
    if (startupError.length) throw new Exception(startupError);
    view.title(options.title);
    view.size(options.width, options.height);
    if (configure) configure(view);
    // A worker can fail after notifying readiness but before navigation.
    if (!atomicLoad(backendFailed)) {
        view.navigate(policy.origin() ~ "/" ~ (options.protectedMode ? "#" ~ token : ""));
        if (!atomicLoad(backendFailed)) view.runLoop();
    }
    stopAndJoin();
    if (runtimeError.length) throw new Exception("Backend runtime failure: " ~ runtimeError);
}

/// Configuration for a local desktop application.
struct DesktopSettings {
    string title = "Desktop Application";
    int width = 1280;
    int height = 800;
    ushort port = 18765;
    bool debugMode = false;
    bool protectedMode = true;

    /// Waiting jobs; active batches are counted separately.
    uint backendQueueCapacity = 256;
    /// Maximum jobs dispatched in one backend timer invocation.
    uint backendBatchSize = 16;
    /// Polling interval (milliseconds), not a handler execution deadline.
    uint backendPollIntervalMs = 20;
    /// UI language for library texts; applications may reuse it (en or de).
    DesktopLanguage language = DesktopLanguage.english;

    void validate() const {
        if (!title.length || width <= 0 || height <= 0 || port == 0)
            throw new Exception("Invalid desktop settings");
        if (protectedMode && debugMode) throw new Exception("Debugging forbidden in protected mode");
        if (backendQueueCapacity == 0 || backendQueueCapacity > 4096)
            throw new Exception("backendQueueCapacity must be between 1 and 4096");
        if (backendBatchSize == 0 || backendBatchSize > 256 || backendBatchSize > backendQueueCapacity)
            throw new Exception("backendBatchSize must be between 1 and min(256, backendQueueCapacity)");
        if (backendPollIntervalMs < 5 || backendPollIntervalMs > 1000)
            throw new Exception("backendPollIntervalMs must be between 5 and 1000");
    }

    static DesktopSettings fromFile(string path) {
        return fromJson(readText(path));
    }

    /// Override fields from environment variables (highest precedence):
    /// VIBE_DESKTOP_TITLE, VIBE_DESKTOP_PORT and the language variables
    /// read by `languageFromEnvironment` (VIBE_DESKTOP_LANGUAGE, LC_ALL,
    /// LC_MESSAGES, LANG). The result is validated.
    DesktopSettings withEnvironment() const {
        import std.process : environment;
        DesktopSettings result = this;
        auto title = environment.get("VIBE_DESKTOP_TITLE", "");
        if (title.length) result.title = title;
        auto port = environment.get("VIBE_DESKTOP_PORT", "");
        if (port.length) {
            try result.port = port.to!ushort;
            catch (Exception) throw new Exception("VIBE_DESKTOP_PORT must be 1-65535");
        }
        result.language = languageFromEnvironment(language);
        result.validate();
        return result;
    }

    /// Parse and validate a JSON settings object. Missing fields use defaults.
    static DesktopSettings fromJson(string text) {
        auto data = parseJSON(text);
        DesktopSettings result;
        if ("title" in data.object) result.title = data["title"].str;
        if ("width" in data.object) result.width = data["width"].integer.to!int;
        if ("height" in data.object) result.height = data["height"].integer.to!int;
        if ("port" in data.object) result.port = data["port"].integer.to!ushort;
        if ("backendQueueCapacity" in data.object) result.backendQueueCapacity = data["backendQueueCapacity"].integer.to!uint;
        if ("backendBatchSize" in data.object) result.backendBatchSize = data["backendBatchSize"].integer.to!uint;
        if ("backendPollIntervalMs" in data.object) result.backendPollIntervalMs = data["backendPollIntervalMs"].integer.to!uint;
        if ("language" in data.object) {
            if (data["language"].type != JSONType.string)
                throw new Exception("language must be a string ('en' or 'de')");
            result.language = parseDesktopLanguage(data["language"].str);
        }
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
    private bool localPdfDownloads;

    this(DesktopSettings options, RouterFactory factory) {
        options.validate();
        if (factory is null) throw new Exception("Router factory required");
        this.options = options;
        this.factory = factory;
    }
    /// Explicit trusted-code opt-in; save destination is selected in native UI.
    void enableLocalPdfDownloads(DesktopCapabilities policy) {
        policy.require(DesktopCapability.saveFileDialog);
        if (started || !options.protectedMode) throw new Exception("Local PDF download requires unstarted protected application");
        localPdfDownloads = true;
    }
    void bind(string name, JSONValue delegate(JSONValue) handler) {
        if (options.protectedMode || started || handler is null) throw new Exception("Invalid binding registration");
        bindings ~= (WebView view) { view.bind(name, handler); };
    }
    void bindAsync(string name, AsyncHandler handler) {
        if (options.protectedMode || started || handler is null) throw new Exception("Invalid binding registration");
        bindings ~= (WebView view) { view.bindAsync(name, handler); };
    }
    /// Shutdown-aware alternative to bindAsync; unavailable in protected mode.
    void bindCancellableAsync(string name, CancellableAsyncHandler handler) {
        if (options.protectedMode || started || handler is null) throw new Exception("Invalid binding registration");
        bindings ~= (WebView view) { view.bindCancellableAsync(name, handler); };
    }
    void run(void delegate(WebView) configure = null) {
        if (started) throw new Exception("DesktopApplication is single-use");
        if (options.protectedMode && configure !is null)
            throw new Exception("GUI configure hook forbidden in protected mode");
        started = true;
        runDesktopImpl(options, null, factory, (WebView view) {
            foreach (registration; bindings) registration(view);
            if (configure !is null) configure(view);
        }, localPdfDownloads);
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

unittest {
    import std.exception : assertThrown;
    auto defaults = DesktopSettings.fromJson("{}");
    assert(defaults.backendQueueCapacity == 256);
    assert(defaults.backendBatchSize == 16);
    assert(defaults.backendPollIntervalMs == 20);
    assert(defaults.protectedMode);
    auto custom = DesktopSettings.fromJson(`{"backendQueueCapacity":64,"backendBatchSize":7,"backendPollIntervalMs":10}`);
    assert(custom.backendQueueCapacity == 64);
    assert(custom.backendBatchSize == 7);
    assert(custom.backendPollIntervalMs == 10);
    auto minimum = DesktopSettings.fromJson(`{"backendQueueCapacity":1,"backendBatchSize":1,"backendPollIntervalMs":5}`);
    assert(minimum.backendQueueCapacity == 1);
    auto maximum = DesktopSettings.fromJson(`{"backendQueueCapacity":4096,"backendBatchSize":256,"backendPollIntervalMs":1000}`);
    assert(maximum.backendBatchSize == 256);
    foreach (invalid; [
        `{"backendQueueCapacity":0}`,
        `{"backendQueueCapacity":4097}`,
        `{"backendQueueCapacity":-1}`,
        `{"backendBatchSize":0}`,
        `{"backendBatchSize":257}`,
        `{"backendQueueCapacity":8,"backendBatchSize":9}`,
        `{"backendPollIntervalMs":4}`,
        `{"backendPollIntervalMs":1001}`,
        `{"backendPollIntervalMs":"20"}`
    ]) assertThrown(DesktopSettings.fromJson(invalid));
}

unittest {
    import std.exception : assertThrown;
    assert(DesktopSettings.fromJson("{}").language == DesktopLanguage.english);
    assert(DesktopSettings.fromJson(`{"language":"de"}`).language == DesktopLanguage.german);
    assert(DesktopSettings.fromJson(`{"language":"de-CH"}`).language == DesktopLanguage.german);
    assertThrown(DesktopSettings.fromJson(`{"language":"fr"}`));
    assertThrown(DesktopSettings.fromJson(`{"language":1}`));
}

unittest {
    import std.process : environment;
    auto saved = environment.get("VIBE_DESKTOP_LANGUAGE", null);
    scope(exit) {
        if (saved is null) environment.remove("VIBE_DESKTOP_LANGUAGE");
        else environment["VIBE_DESKTOP_LANGUAGE"] = saved;
    }
    environment["VIBE_DESKTOP_LANGUAGE"] = "de";
    assert(DesktopSettings.init.withEnvironment().language == DesktopLanguage.german);
}

unittest {
    auto token = new BackendCancellationToken;
    assert(!token.isCancellationRequested);
    token.requestCancellation();
    token.requestCancellation();
    assert(token.isCancellationRequested);
}

unittest {
    import std.exception : assertThrown;
    static URLRouter factory() { return new URLRouter; }
    static JSONValue handler(JSONValue args, BackendCancellationToken token) { return args; }
    auto protectedApp = new DesktopApplication(DesktopSettings.init, &factory);
    assertThrown(protectedApp.bindCancellableAsync("blocked", &handler));
}

unittest {
    import std.exception : assertThrown;
    import vibe.webview.capabilities : CapabilityDenied;
    static URLRouter factory() { return new URLRouter; }
    auto app = new DesktopApplication(DesktopSettings.init, &factory);
    assertThrown!CapabilityDenied(app.enableLocalPdfDownloads(DesktopCapabilities.init));
    auto granted = DesktopCapabilities.grant(DesktopCapability.saveFileDialog);
    app.enableLocalPdfDownloads(granted);
    assert(app.localPdfDownloads);
    auto settings = DesktopSettings.init;
    settings.protectedMode = false;
    auto unprotected = new DesktopApplication(settings, &factory);
    assertThrown(unprotected.enableLocalPdfDownloads(granted));
}
