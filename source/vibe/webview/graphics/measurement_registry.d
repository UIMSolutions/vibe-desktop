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
                          "measurements": JSONValue(rows)]);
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
}
