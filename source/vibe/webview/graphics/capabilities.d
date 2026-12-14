module vibe.webview.graphics.capabilities;

import std.json : JSONValue, JSONType;

/// Reported by the browser; advisory only, never an authorization decision.
struct GraphicsCapabilities {
    bool svg;
    bool canvas2d;
    bool webgl1;
    bool webgl2;
    bool webgpu;

    static GraphicsCapabilities fromJSON(JSONValue value) {
        if (value.type != JSONType.object)
            throw new Exception("Expected graphics capability object");
        GraphicsCapabilities result;
        result.svg = readFlag(value, "svg");
        result.canvas2d = readFlag(value, "canvas2d");
        result.webgl1 = readFlag(value, "webgl1");
        result.webgl2 = readFlag(value, "webgl2");
        result.webgpu = readFlag(value, "webgpu");
        return result;
    }

    private static bool readFlag(JSONValue value, string key) {
        auto p = key in value.object;
        if (p is null || (p.type != JSONType.true_ && p.type != JSONType.false_))
            throw new Exception("Invalid graphics capability: " ~ key);
        return p.type == JSONType.true_;
    }

    string preferred3D() const {
        return webgl2 ? "webgl2" : webgl1 ? "webgl" : "none";
    }
}

unittest {
    import std.json : parseJSON;
    import std.exception : assertThrown;
    auto c = GraphicsCapabilities.fromJSON(parseJSON(
        `{"svg":true,"canvas2d":true,"webgl1":true,"webgl2":false,"webgpu":false}`));
    assert(c.svg && c.canvas2d && c.preferred3D == "webgl");
    c.webgl2 = true;
    assert(c.preferred3D == "webgl2");
    assertThrown(GraphicsCapabilities.fromJSON(parseJSON("{}")));
}
