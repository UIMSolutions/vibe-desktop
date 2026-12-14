module vibe.webview.resources.mime;

import std.path : extension;
import std.string : toLower;

string resourceMime(string path) {
    switch (path.extension.toLower()) {
        case ".html": return "text/html; charset=utf-8";
        case ".css": return "text/css; charset=utf-8";
        case ".js": case ".mjs": return "application/javascript; charset=utf-8";
        case ".json": return "application/json";
        case ".svg": return "image/svg+xml";
        case ".png": return "image/png";
        case ".jpg": case ".jpeg": return "image/jpeg";
        case ".webp": return "image/webp";
        case ".ico": return "image/x-icon";
        case ".woff": return "font/woff";
        case ".woff2": return "font/woff2";
        default: return "application/octet-stream";
    }
}
unittest {
    assert(resourceMime("/app.JS") == "application/javascript; charset=utf-8");
    assert(resourceMime("/assets/font.woff2") == "font/woff2");
    assert(resourceMime("/unknown") == "application/octet-stream");
}
