module vibe.webview.signature;

import std.json : JSONValue, JSONType, parseJSON;

/// Handwritten marks only; no pressure, timing, identity or cryptographic proof.
struct SignaturePoint { uint x; uint y; }

struct CapturedSignature {
    enum maxDimension = 4096;
    enum maxStrokes = 64;
    enum maxPoints = 8192;
    enum maxJsonBytes = 512 * 1024;
    uint width;
    uint height;
    SignaturePoint[][] strokes;

    /// Structural equality; nested dynamic arrays must not compare by address.
    bool opEquals(const CapturedSignature other) const {
        if (width != other.width || height != other.height ||
            strokes.length != other.strokes.length) return false;
        foreach (i, stroke; strokes)
            if (stroke != other.strokes[i]) return false;
        return true;
    }

    size_t pointCount() const {
        size_t count;
        foreach (stroke; strokes) count += stroke.length;
        return count;
    }

    /// Reject empty or oversized marks and coordinates outside the canvas.
    void validate() const {
        if (!width || !height || width > maxDimension || height > maxDimension)
            throw new Exception("Invalid signature canvas dimensions");
        if (!strokes.length || strokes.length > maxStrokes)
            throw new Exception("Invalid signature stroke count");
        size_t total;
        foreach (stroke; strokes) {
            if (!stroke.length || stroke.length > maxPoints - total)
                throw new Exception("Invalid signature point count");
            total += stroke.length;
            foreach (point; stroke)
                if (point.x > width || point.y > height)
                    throw new Exception("Signature point outside canvas");
        }
    }

    /// Coordinates only, using the same schema as the reusable canvas widget.
    string toJson() const {
        validate();
        JSONValue[] rows;
        foreach (stroke; strokes) {
            JSONValue[] points;
            foreach (point; stroke)
                points ~= JSONValue([JSONValue(point.x), JSONValue(point.y)]);
            rows ~= JSONValue(points);
        }
        auto result = JSONValue([
            "schemaVersion": JSONValue(1),
            "width": JSONValue(width),
            "height": JSONValue(height),
            "strokes": JSONValue(rows)
        ]);
        return result.toString();
    }

    /// Parse the bounded v1 schema; callers own the confidentiality of input.
    static CapturedSignature fromJson(string text) {
        if (!text.length || text.length > maxJsonBytes)
            throw new Exception("Signature JSON size limit exceeded");
        auto root = parseJSON(text);
        if (root.type != JSONType.object || root.object.length != 4 ||
            !("schemaVersion" in root.object) || !("width" in root.object) ||
            !("height" in root.object) || !("strokes" in root.object))
            throw new Exception("Invalid signature schema");
        if (boundedInt(root["schemaVersion"], 1) != 1)
            throw new Exception("Unsupported signature schema");
        CapturedSignature result;
        result.width = boundedInt(root["width"], maxDimension);
        result.height = boundedInt(root["height"], maxDimension);
        auto rows = root["strokes"].array;
        if (!rows.length || rows.length > maxStrokes)
            throw new Exception("Invalid signature stroke count");
        size_t total;
        foreach (row; rows) {
            auto values = row.array;
            if (!values.length || values.length > maxPoints - total)
                throw new Exception("Invalid signature point count");
            total += values.length;
            SignaturePoint[] stroke;
            foreach (value; values) {
                auto pair = value.array;
                if (pair.length != 2) throw new Exception("Expected x/y coordinates only");
                stroke ~= SignaturePoint(boundedInt(pair[0], result.width),
                                        boundedInt(pair[1], result.height));
            }
            result.strokes ~= stroke;
        }
        result.validate();
        return result;
    }

    private static uint boundedInt(JSONValue value, uint maximum) {
        if (value.type != JSONType.integer || value.integer < 0 ||
            value.integer > maximum)
            throw new Exception("Invalid signature integer");
        return cast(uint) value.integer;
    }
}

unittest {
    import std.exception : assertThrown;
    auto mark = CapturedSignature.fromJson(
        `{"schemaVersion":1,"width":640,"height":200,"strokes":[[[0,0],[640,200]],[[17,20]]]}`);
    assert(mark.pointCount() == 3);
    assert(mark.strokes[0][1] == SignaturePoint(640, 200));
    auto restored = CapturedSignature.fromJson(mark.toJson());
    assert(restored == mark);
    restored.strokes[0][0].x = 1;
    assert(restored != mark);
    restored.strokes[0][0].x = 0;
    restored.width = 641;
    assert(restored != mark);
    foreach (invalid; [
        `{"schemaVersion":1,"width":640,"height":200,"strokes":[]}`,
        `{"schemaVersion":1,"width":0,"height":200,"strokes":[[[0,0]]]}`,
        `{"schemaVersion":1,"width":640,"height":200,"strokes":[[]]}`,
        `{"schemaVersion":1,"width":640,"height":200,"strokes":[[[641,0]]]}`,
        `{"schemaVersion":1,"width":640,"height":200,"strokes":[[[-1,0]]]}`,
        `{"schemaVersion":1,"width":640,"height":200,"strokes":[[[1.5,0]]]}`,
        `{"schemaVersion":1,"width":640,"height":200,"strokes":[[[1,2,0]]]}`,
        `{"schemaVersion":2,"width":640,"height":200,"strokes":[[[0,0]]]}`
    ]) assertThrown(CapturedSignature.fromJson(invalid));
    mark.strokes = [new SignaturePoint[CapturedSignature.maxPoints + 1]];
    assertThrown(mark.validate());
}
