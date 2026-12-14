# Embedded Resource Management (initial API)

Architecture decision: applications must be able to run their local core functionality without cloud connectivity. Bundle UI assets at compile time, avoid external CDNs and keep business logic local. Federation and synchronization are separate optional capabilities.

```d
import vibe.webview.resources;
import vibe.http.router : URLRouter;

URLRouter createRouter() {
    auto router = new URLRouter;
    auto assets = new ResourceRegistry;
    assets.addText("/", import("index.html"));
    assets.addText("/app.js", import("app.js"));
    assets.addText("/style.css", import("tabler.min.css"));
    mountResources(router, assets);
    return router;
}
```

DUB stringImportPaths must include the resource directories. The application explicitly registers each resource; automatic directory discovery and build-time manifest generation are future work.

The registry accepts binary and text data, copies mutable input, assigns MIME types, computes SHA-256 digests and exposes a sorted manifest. Digests are informational fingerprints of registered bytes, not signatures or comparisons against an independent trusted manifest. Duplicate, noncanonical and pattern-like routes are rejected. Mount before serving on the backend thread; mounting seals the registry.

Protected mode is unchanged: only /, /index.html, /app.js and /style.css are public bootstrap paths. Other resources still require a session token, including ordinary image/font requests which cannot add a custom header directly. Do not mount confidential data or business endpoints as assets. Additional public assets need an explicit security design. No filesystem reads, directory traversal, or wildcard resource routes are introduced.

Linux still requires system GTK/WebKitGTK and other linked runtime libraries. Initial dependency builds may require network access; offline build provisioning and independent signed asset manifests remain open. Local runtime storage is not automatically encrypted.

The Tabler Dashboard and Neko Desktop reference applications use this API. Existing CI runtime smoke tests exercise their resource responses from empty working directories.
