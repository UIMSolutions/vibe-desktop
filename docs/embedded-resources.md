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

DUB stringImportPaths must include the resource directories. Explicit resource registration is supported, or generate registrations automatically using the Python 3.9+ resource compiler:

```sh
python3 tools/resource-compiler.py \
    --root examples/tabler-dashboard/assets \
    --output examples/tabler-dashboard/.dub/resources/embedded_assets.inc \
    --manifest examples/tabler-dashboard/.dub/resources/manifest.json \
    --mixin
```

With the asset root and generated directory in stringImportPaths, use `mixin(import("embedded_assets.inc"));` at module scope and call `registerEmbeddedResources(assets);` in the router factory. Without --mixin, the tool outputs a regular D module (set --module to its qualified name).

The generator scans a dedicated trusted asset directory recursively, maps root index.html to /, rejects hidden entries, symlinks, invalid path segments and oversized bundles (32 MiB), and produces a deterministic sorted-by-file manifest with byte counts and SHA-256 fingerprints. The compiler hashes each file in 64 KiB chunks and retains only file metadata, rather than holding all asset bytes in memory. The 32 MiB aggregate limit and manifest format are unchanged. Output and manifest must be outside the asset root. Only put intended UI assets in that directory. Manifest fingerprints describe files at generation time, not an independently signed integrity guarantee. Keep assets unchanged during the build.

Both Tabler examples automatically invoke this generator via DUB preGenerateCommands for their application asset directories. The separately downloaded and pinned vendor CSS is still registered explicitly as /style.css; this avoids ambiguous import paths and preserves the existing bootstrap URL.

The registry accepts binary and text data, copies mutable input, assigns MIME types, computes SHA-256 digests and exposes a sorted manifest. Digests are informational fingerprints of registered bytes, not signatures or comparisons against an independent trusted manifest. Duplicate, noncanonical and pattern-like routes are rejected. Mount before serving on the backend thread; mounting seals the registry.

Protected mode is unchanged: only /, /index.html, /app.js and /style.css are public bootstrap paths. Other resources still require a session token, including ordinary image/font requests which cannot add a custom header directly. Do not mount confidential data or business endpoints as assets. Additional public assets need an explicit security design. No filesystem reads, directory traversal, or wildcard resource routes are introduced.

Linux still requires system GTK/WebKitGTK and other linked runtime libraries. Initial dependency builds may require network access; offline build provisioning and independent signed asset manifests remain open. Local runtime storage is not automatically encrypted.

The Tabler Dashboard and Neko Desktop reference applications use this API. Existing CI runtime smoke tests exercise their resource responses from empty working directories.
