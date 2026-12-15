module vibe.webview.graphics.measurement_registry;

import vibe.webview.graphics.measurement;
import std.exception : enforce;
import std.math : isFinite, PI;
import std.json : JSONValue;
import std.conv : to;

enum MeasurementKind { distance, angle }
struct MeasurementAnchor {
    string componentId;
    Point3 local;
    Point3 world;
}
struct MeasurementRecord {
    ulong id;
    string name;
    MeasurementKind kind;
    MeasurementAnchor[] anchors;
    double millimetersPerUnit;
    double explosion;
    double value;
    string unit;
}

/// Session-local registry of immutable-by-copy measurement snapshots.
/// World points describe the displayed configuration at capture time.
final class MeasurementRegistry {
    private MeasurementRecord[] records;
    private ulong nextId = 1;
    private string assemblyId;

    this(string assemblyId) {
        enforce(assemblyId.length > 0, "Assembly ID required");
        this.assemblyId = assemblyId;
    }

    ulong add(string name, MeasurementKind kind, const(MeasurementAnchor)[] anchors,
              double millimetersPerUnit, double explosion) {
        enforce(name.length > 0 && name.length <= 160, "Invalid measurement name");
        enforce(records.length < 500 && nextId < ulong.max, "Measurement capacity reached");
        enforce(kind == MeasurementKind.distance || kind == MeasurementKind.angle, "Invalid measurement kind");
        enforce(anchors.length == (kind == MeasurementKind.distance ? 2 : 3), "Invalid anchor count");
        enforce(isFinite(millimetersPerUnit) && millimetersPerUnit >= 0.000001 &&
                millimetersPerUnit <= 1_000_000, "Invalid length scale");
        enforce(isFinite(explosion) && explosion >= 0 && explosion <= 1, "Invalid explosion factor");
        foreach (a; anchors) {
            enforce(a.componentId.length > 0 && a.componentId.length <= 160, "Invalid component ID");
            foreach (v; a.local) enforce(isFinite(v), "Invalid local point");
            foreach (v; a.world) enforce(isFinite(v), "Invalid world point");
        }
        double value;
        string unit;
        if (kind == MeasurementKind.distance) {
            value = distance3D(anchors[0].world, anchors[1].world) * millimetersPerUnit;
            unit = "mm";
        } else {
            value = angle3D(anchors[0].world, anchors[1].world, anchors[2].world) * 180 / PI;
            unit = "deg";
        }
        enforce(isFinite(value), "Measurement overflow");
        auto id = nextId++;
        records ~= MeasurementRecord(id, name, kind, anchors.dup, millimetersPerUnit,
                                     explosion, value, unit);
        return id;
    }

    bool remove(ulong id) {
        foreach (i, ref record; records) {
            if (record.id == id) {
                records = records[0..i] ~ records[i+1..$];
                return true;
            }
        }
        return false;
    }

    MeasurementRecord[] list() {
        auto result = records.dup;
        foreach (ref record; result) record.anchors = record.anchors.dup;
        return result;
    }

    /// Restore a complete snapshot, preserving IDs and recalculating results.
    static MeasurementRegistry restore(string assemblyId, JSONValue document) {
        enforce(document["schemaVersion"].integer == 1, "Unsupported protocol version");
        enforce(document["assemblyId"].str == assemblyId, "Assembly mismatch");
        auto result = new MeasurementRegistry(assemblyId);
        auto rows = document["measurements"].array;
        enforce(rows.length <= 500, "Too many measurements");
        ulong last;
        foreach (row; rows) {
            auto id = row["id"].str.to!ulong;
            enforce(id > last && id < ulong.max, "Invalid measurement ID");
            auto kind = row["kind"].str;
            enforce(kind == "distance" || kind == "angle", "Invalid measurement kind");
            MeasurementAnchor[] anchors;
            foreach (a; row["anchors"].array) {
                enforce(anchors.length < 3, "Too many anchors");
                anchors ~= MeasurementAnchor(a["componentId"].str,
                    readPoint(a["local"]), readPoint(a["world"]));
            }
            result.nextId = id;
            result.add(row["name"].str,
                kind == "distance" ? MeasurementKind.distance : MeasurementKind.angle,
                anchors, readNumber(row["millimetersPerUnit"]), readNumber(row["explosion"]));
            last = id;
        }
        auto next = document["nextId"].str.to!ulong;
        enforce(next > last && next > 0, "Invalid next ID");
        result.nextId = next;
        return result;
    }

    private static double readNumber(JSONValue v) {
        import std.json : JSONType;
        if (v.type == JSONType.integer) return cast(double)v.integer;
        if (v.type == JSONType.uinteger) return cast(double)v.uinteger;
        return v.floating;
    }
    private static Point3 readPoint(JSONValue v) {
        enforce(v.array.length == 3, "Invalid point");
        Point3 p;
        foreach (i; 0 .. 3) p[i] = readNumber(v.array[i]);
        return p;
    }

    JSONValue protocol() {
        JSONValue[] rows;
        foreach (record; records) {
            JSONValue[] anchors;
            foreach (a; record.anchors) {
                JSONValue[] local, world;
                foreach (v; a.local) local ~= JSONValue(v);
                foreach (v; a.world) world ~= JSONValue(v);
                anchors ~= JSONValue(["componentId": JSONValue(a.componentId),
                    "local": JSONValue(local), "world": JSONValue(world)]);
            }
            rows ~= JSONValue(["id": JSONValue(record.id.to!string),
                "name": JSONValue(record.name), "kind": JSONValue(record.kind.to!string),
                "anchors": JSONValue(anchors), "value": JSONValue(record.value),
                "unit": JSONValue(record.unit), "millimetersPerUnit": JSONValue(record.millimetersPerUnit),
                "explosion": JSONValue(record.explosion)]);
        }
        return JSONValue(["schemaVersion": JSONValue(1), "assemblyId": JSONValue(assemblyId),
                          "measurements": JSONValue(rows), "nextId": JSONValue(nextId.to!string)]);
    }
}

unittest {
    import std.exception : assertThrown;
    auto registry = new MeasurementRegistry("ASM");
    auto a = MeasurementAnchor("P1", [0.0,0,0], [0.0,0,0]);
    auto b = MeasurementAnchor("P2", [0.0,0,0], [3.0,4,0]);
    auto id = registry.add("Gap", MeasurementKind.distance, [a,b], 10, 0.5);
    assert(registry.list()[0].value == 50);
    auto copy = registry.list();
    copy[0].anchors[0].world[0] = 100;
    assert(registry.list()[0].anchors[0].world[0] == 0);
    assert(registry.protocol()["measurements"].array.length == 1);
    assertThrown(registry.add("Invalid", MeasurementKind.distance, [a], 1, 0));
    assertThrown(registry.add("Invalid", MeasurementKind.distance, [a,b], 0, 0));
    assert(registry.remove(id));
    assert(!registry.remove(id) && registry.list().length == 0);
    auto next = registry.add("Again", MeasurementKind.distance, [a,b], 1, 0);
    assert(next > id);
    auto restored = MeasurementRegistry.restore("ASM", registry.protocol());
    assert(restored.list()[0].id == next);
    assert(restored.list()[0].value == 5);
    assert(restored.remove(next));
    auto empty = MeasurementRegistry.restore("ASM", restored.protocol());
    assert(empty.add("After restart", MeasurementKind.distance, [a,b], 1, 0) > next);
    assertThrown(MeasurementRegistry.restore("OTHER", registry.protocol()));
}
