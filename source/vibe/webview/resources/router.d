module vibe.webview.resources.router;

import vibe.webview.resources.registry;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;

private auto resourceHandler(EmbeddedResource resource) {
    return (HTTPServerRequest req, HTTPServerResponse res) {
        res.headers["X-Content-Type-Options"] = "nosniff";
        res.writeBody(resource.data, resource.mime);
    };
}

/// Register exact GET routes before serving. Protected-mode authentication
/// remains unchanged; only the existing four bootstrap paths are public.
void mountResources(URLRouter router, ResourceRegistry registry) {
    if (router is null || registry is null) throw new Exception("Resource router and registry required");
    registry.seal();
    foreach (resource; registry.manifest())
        router.get(resource.path, resourceHandler(resource));
}
