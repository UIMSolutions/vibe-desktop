module vibe.webview.document_signature;

public import vibe.webview.signature : CapturedSignature;
import std.json : JSONValue, JSONType, parseJSON;
import std.digest.sha : sha256Of;

// Shared by the document mark and release manifest; do not log digests.
package string documentSha256Hex(const(ubyte)[] bytes) {
    auto digest = sha256Of(bytes);
    enum digits = "0123456789abcdef";
    char[64] encoded;
    foreach (i, b; digest) {
        encoded[2*i] = digits[b >> 4];
        encoded[2*i+1] = digits[b & 15];
    }
    return encoded[].idup;
}

/// Separate document mark record. An editable JSON sidecar is not a digital signature.
struct DocumentMarkRecord {
    string documentSha256;
    CapturedSignature mark;

    enum maxJsonBytes = CapturedSignature.maxJsonBytes + 1024;

    void validate() const {
        if (documentSha256.length != 64)
            throw new Exception("Expected SHA-256 document digest");
        foreach (c; documentSha256)
            if (!((c >= '0' && c <= '9') || (c >= 'a' && c <= 'f')))
                throw new Exception("Expected lowercase SHA-256 document digest");
        mark.validate();
    }

    /// Check exact source document bytes, not identity or authenticity.
    bool matchesDocument(const(ubyte)[] document) const {
        validate();
        return documentSha256 == documentSha256Hex(document);
    }

    string toJson() const {
        validate();
        return JSONValue([
            "schemaVersion": JSONValue(1),
            "documentSha256": JSONValue(documentSha256),
            "mark": parseJSON(mark.toJson())
        ]).toString();
    }

    static DocumentMarkRecord fromJson(string text) {
        if (!text.length || text.length > maxJsonBytes)
            throw new Exception("Document mark JSON size limit exceeded");
        auto root = parseJSON(text);
        if (root.type != JSONType.object || root.object.length != 3 ||
            !("schemaVersion" in root.object) || !("documentSha256" in root.object) ||
            !("mark" in root.object) || root["schemaVersion"].type != JSONType.integer ||
            root["schemaVersion"].integer != 1 || root["documentSha256"].type != JSONType.string)
            throw new Exception("Invalid document mark schema");
        auto record = DocumentMarkRecord(root["documentSha256"].str,
            CapturedSignature.fromJson(root["mark"].toString()));
        record.validate();
        return record;
    }
}

unittest {
    import std.exception : assertThrown;
    enum sample = `{"schemaVersion":1,"documentSha256":"ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad","mark":{"schemaVersion":1,"width":640,"height":200,"strokes":[[[1,2]]]}}`;
    auto record = DocumentMarkRecord.fromJson(sample);
    const ubyte[] abc = [97, 98, 99];
    assert(record.matchesDocument(abc));
    assert(!record.matchesDocument([cast(ubyte) 98]));
    auto roundTrip = DocumentMarkRecord.fromJson(record.toJson());
    assert(roundTrip.documentSha256 == record.documentSha256);
    assert(roundTrip.mark == record.mark);
    record.documentSha256 = "wrong";
    assertThrown(record.validate());
    assertThrown(DocumentMarkRecord.fromJson(`{"schemaVersion":1,"documentSha256":"a","mark":{}}`));
    assertThrown(DocumentMarkRecord.fromJson("{}"));
}
