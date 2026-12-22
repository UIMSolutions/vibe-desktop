module vibe.desktop.resources;

public import vibe.webview.resources;

unittest {
    import current = vibe.desktop.resources.registry;
    import legacy = vibe.webview.resources.registry;
    import mime = vibe.desktop.resources.mime;
    import router = vibe.desktop.resources.router;
    import oldRouter = vibe.webview.resources.router;
    static assert(is(current.ResourceRegistry == legacy.ResourceRegistry));
    static assert(is(current.EmbeddedResource == legacy.EmbeddedResource));
    static assert(is(ResourceRegistry == current.ResourceRegistry));
    assert(&router.mountResources == &oldRouter.mountResources);
    assert(mime.resourceMime("/index.html") == "text/html; charset=utf-8");
    auto registry = new current.ResourceRegistry;
    registry.addText("/", "hello");
    assert(registry.manifest().length == 1);
}
