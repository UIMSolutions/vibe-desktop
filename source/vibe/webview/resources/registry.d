module vibe.webview.resources.registry;

import vibe.webview.resources.mime;
import std.digest.sha : sha256Of;
import std.algorithm.sorting : sort;
import std.string : split;

struct EmbeddedResource {
    string path;
    string mime;
    immutable(ubyte)[] data;
    ubyte[32] digest;
}

/// Only literal, canonical URL paths; no patterns, query, traversal or escapes.
bool validResourcePath(string path) {
    if (path == "/") return true;
    if (path.length < 2 || path[0] != '/') return false;
    foreach (segment; path[1 .. $].split("/")) {
        if (!segment.length || segment == "." || segment == "..") return false;
        foreach (c; segment)
            if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') ||
                  (c >= '0' && c <= '9') || c == '-' || c == '_' || c == '.'))
                return false;
    }
    return true;
}

/// Build on the backend thread before registering routes. No filesystem reads.
final class ResourceRegistry {
    private EmbeddedResource[string] entries;
    private bool sealed;
    void add(string path, const(ubyte)[] bytes, string mime = "") {
        if (sealed) throw new Exception("Resource registry is sealed");
        if (!validResourcePath(path) || path in entries)
            throw new Exception("Invalid or duplicate resource path: " ~ path);
        if (!mime.length) mime = path == "/" ? resourceMime("/index.html") : resourceMime(path);
        foreach (c; mime)
            if (c < 32 || c >= 127) throw new Exception("Invalid resource MIME");
        auto data = bytes.idup;
        entries[path] = EmbeddedResource(path, mime, data, sha256Of(data));
    }
    void addText(string path, string data, string mime = "") {
        add(path, cast(const(ubyte)[]) data, mime);
    }
    void seal() { sealed = true; }
    EmbeddedResource[] manifest() {
        auto result = entries.values;
        result.sort!((a,b) => a.path < b.path);
        return result;
    }
}
unittest {
    import std.exception : assertThrown;
    auto r = new ResourceRegistry;
    r.addText("/", "hello");
    ubyte[] input = [0, 255, 1];
    r.add("/a.png", input);
    input[0] = 99;
    auto m = r.manifest();
    assert(m.length == 2 && m[0].path == "/");
    assert(m[1].data == [0, 255, 1]);
    assert(m[0].digest == sha256Of("hello"));
    assertThrown(r.addText("/", "duplicate"));
    foreach (path; ["relative", "/a/../b", "/a//b", "/a?b", "/a%2fb", "/a*"])
        assertThrown(r.addText(path, "bad"));
    assertThrown(r.addText("/bad", "x", "text/plain\r\nX: y"));
    r.seal();
    assertThrown(r.addText("/new", "x"));
}
