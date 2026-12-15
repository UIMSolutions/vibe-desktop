module vibe.webview.resources.mime;

import std.path : extension;
import std.string : toLower;

string resourceMime(string path) {
    switch (path.extension.toLower()) {
        case ".html": return "text/html; charset=utf-8";
        case ".css": return "text/css; charset=utf-8";
        case ".js": case ".mjs": return "application/javascript; charset=utf-8";
        case ".pdf": return "application/pdf";
        case ".json": return "application/json";
        case ".svg": return "image/svg+xml";
        case ".png": return "image/png";
        case ".jpg": case ".jpeg": return "image/jpeg";
        case ".webp": return "image/webp";
        case ".ico": return "image/x-icon";
        case ".woff": return "font/woff";
        case ".woff2": return "font/woff2";
        case ".gltf": return "model/gltf+json";
        case ".glb": return "model/gltf-binary";
        case ".obj": return "model/obj";
        case ".stl": return "model/stl";
        case ".ktx2": return "image/ktx2";
        case ".glsl": case ".vert": case ".frag": case ".wgsl": return "text/plain; charset=utf-8";
        case ".geojson": return "application/geo+json";
        case ".wasm": return "application/wasm";
        default: return "application/octet-stream";
    }
}
unittest {
    assert(resourceMime("/app.JS") == "application/javascript; charset=utf-8");
    assert(resourceMime("/assets/font.woff2") == "font/woff2");
    assert(resourceMime("/part.GLB") == "model/gltf-binary");
    assert(resourceMime("/map.geojson") == "application/geo+json");
    assert(resourceMime("/decoder.wasm") == "application/wasm");
    assert(resourceMime("/document.pdf") == "application/pdf");
    assert(resourceMime("/unknown") == "application/octet-stream");
}
