module app;
import vibe.webview;
import vibe.webview.resources;
import vibe.webview.graphics.assembly;
import vibe.webview.graphics.scene;
import vibe.webview.graphics.models;
import vibe.webview.graphics.measurement;
import vibe.webview.graphics.measurement_registry;
import vibe.webview.graphics.tolerance;
import measurement_store;
import std.file : mkdirRecurse;
import std.path : buildPath, expandTilde;
import std.process : environment;
import std.conv : to;
import std.exception : enforce;
import std.json : JSONType;
import std.json : JSONValue, parseJSON;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;

private AssemblyModel sampleAssembly() {
    auto data = parseJSON(import("assembly.json"));
    AssemblyNode[] nodes;
    AssemblyNode root;
    root.id = data["id"].str;
    root.name = data["name"].str;
    nodes ~= root;
    foreach (group; data["groups"].array) {
        AssemblyNode g;
        g.id = group["id"].str;
        g.name = group["name"].str;
        g.parentId = root.id;
        nodes ~= g;
        foreach (part; group["parts"].array) {
            AssemblyNode p;
            p.id = part["id"].str;
            p.parentId = g.id;
            p.name = part["name"].str;
            p.partNumber = part["number"].str;
            p.material = part["material"].str;
            if (p.id == "P2" || p.id == "P3") p.modelResource = "housing";
            foreach (i; 0 .. 3) {
                auto v = part["position"].array[i];
                p.translation[i] = v.type == JSONType.integer ? cast(double)v.integer : v.floating;
            }
            nodes ~= p;
        }
    }
    return new AssemblyModel(nodes);
}
private Point3 parsePoint(string input) {
    auto values = parseJSON(input).array;
    enforce(values.length == 3, "Expected three coordinates");
    Point3 result;
    foreach (i; 0 .. 3) {
        auto v = values[i];
        if (v.type == JSONType.integer) result[i] = cast(double)v.integer;
        else if (v.type == JSONType.uinteger) result[i] = cast(double)v.uinteger;
        else result[i] = v.floating;
    }
    return result;
}
URLRouter createRouter() {
    auto assembly = sampleAssembly();
    auto directory = buildPath(environment.get("XDG_DATA_HOME", expandTilde("~/.local/share")), "vibe-webview", "assembly-viewer");
    mkdirRecurse(directory);
    auto store = new MeasurementStore(buildPath(directory, "measurements.sqlite"), assembly.root().id);
    auto measurements = store.load();
    bool[string] knownComponents;
    foreach (node; assembly.occurrences()) knownComponents[node.id] = true;
    auto models = new ModelRegistry;
    models.add("housing", cast(const(ubyte)[]) import("sample.glb"));
    models.validateReferences(assembly);
    models.seal();
    auto router = new URLRouter;
    auto assets = new ResourceRegistry;
    assets.addText("/", import("index.html"));
    assets.addText("/app.js", import("app.js"));
    assets.addText("/style.css", import("style.css"));
    mountResources(router, assets);
    router.get("/api/assembly", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(import("assembly.json"), "application/json");
    });
    router.get("/api/scene", (HTTPServerRequest req, HTTPServerResponse res) {
        JSONValue[] rows;
        foreach (node; buildSceneGraph(assembly)) {
            JSONValue[] local, world;
            foreach (v; node.local.values) local ~= JSONValue(v);
            foreach (v; node.world.values) world ~= JSONValue(v);
            rows ~= JSONValue(["id": JSONValue(node.id),
                               "parentId": JSONValue(node.parentId),
                               "modelResource": JSONValue(node.modelResource),
                               "local": JSONValue(local), "world": JSONValue(world)]);
        }
        res.writeBody(JSONValue(rows).toString(), "application/json");
    });
    router.get("/api/models/housing", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(models.lookup("housing").bytes, "model/gltf-binary");
    });
    router.get("/api/bom", (HTTPServerRequest req, HTTPServerResponse res) {
        JSONValue[] rows;
        foreach (line; assembly.billOfMaterials()) {
            import std.conv : to;
            rows ~= JSONValue(["number": JSONValue(line.partNumber),
                               "quantity": JSONValue(line.quantity.to!string)]);
        }
        res.writeBody(JSONValue(rows).toString(), "application/json");
    });
    router.post("/api/measure", (HTTPServerRequest req, HTTPServerResponse res) {
        try {
            auto kind = req.form["kind"];
            auto a = parsePoint(req.form["a"]);
            auto b = parsePoint(req.form["b"]);
            double value;
            string unit;
            if (kind == "distance") {
                value = distance3D(a,b);
                unit = "model-unit";
            } else if (kind == "angle") {
                value = angle3D(a,b,parsePoint(req.form["c"]));
                unit = "rad";
            } else throw new Exception("Unknown measurement");
            res.writeBody(JSONValue(["value": JSONValue(value), "unit": JSONValue(unit)]).toString(), "application/json");
        } catch (Exception) {
            res.statusCode = 400;
            res.writeBody("Invalid measurement", "text/plain");
        }
    });
    router.get("/api/measurements", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(measurements.protocol().toString(), "application/json");
    });
    router.post("/api/measurements", (HTTPServerRequest req, HTTPServerResponse res) {
        try {
            auto kind = req.form["kind"];
            enforce(kind == "distance" || kind == "angle", "Unknown kind");
            auto input = req.form["anchors"];
            enforce(input.length <= 8192, "Anchor payload too large");
            auto items = parseJSON(input).array;
            enforce(items.length == (kind == "distance" ? 2 : 3), "Invalid anchor count");
            MeasurementAnchor[] anchors;
            foreach (item; items) {
                auto id = item["componentId"].str;
                enforce((id in knownComponents) !is null, "Unknown component");
                anchors ~= MeasurementAnchor(id, parsePoint(item["local"].toString()),
                                                   parsePoint(item["world"].toString()));
            }
            auto candidate = MeasurementRegistry.restore(assembly.root().id, measurements.protocol());
            auto id = candidate.add(req.form["name"],
                kind == "distance" ? MeasurementKind.distance : MeasurementKind.angle,
                anchors, req.form["scale"].to!double, req.form["explosion"].to!double);
            store.save(candidate);
            measurements = candidate;
            res.writeBody(JSONValue(["id": JSONValue(id.to!string)]).toString(), "application/json");
        } catch (Exception) {
            res.statusCode = 400;
            res.writeBody("Invalid measurement snapshot", "text/plain");
        }
    });
    router.post("/api/measurements/remove", (HTTPServerRequest req, HTTPServerResponse res) {
        try {
            auto candidate = MeasurementRegistry.restore(assembly.root().id, measurements.protocol());
            if (!candidate.remove(req.form["id"].to!ulong)) {
                res.statusCode = 404;
                res.writeBody("Unknown measurement", "text/plain");
                return;
            }
            store.save(candidate);
            measurements = candidate;
            res.writeBody("ok", "text/plain");
        } catch (Exception) {
            res.statusCode = 400;
            res.writeBody("Invalid measurement ID", "text/plain");
        }
    });
    router.post("/api/measurements/tolerance", (HTTPServerRequest req, HTTPServerResponse res) {
        try {
            auto id = req.form["id"].to!ulong;
            auto candidate = MeasurementRegistry.restore(assembly.root().id, measurements.protocol());
            bool found;
            if (req.form["action"] == "clear") found = candidate.clearTolerance(id);
            else {
                enforce(req.form["action"] == "set", "Unknown action");
                auto unit = req.form["unit"];
                enforce(unit == "mm" || unit == "deg", "Unknown unit");
                found = candidate.setTolerance(id, ToleranceSpec(req.form["nominal"].to!double,
                    req.form["lower"].to!double, req.form["upper"].to!double,
                    unit == "mm" ? ToleranceUnit.millimeter : ToleranceUnit.degree));
            }
            if (!found) { res.statusCode = 404; res.writeBody("Unknown measurement", "text/plain"); return; }
            store.save(candidate);
            measurements = candidate;
            res.writeBody("ok", "text/plain");
        } catch (Exception) {
            res.statusCode = 400;
            res.writeBody("Invalid tolerance or storage failure", "text/plain");
        }
    });
    router.get("/api/licenses", (HTTPServerRequest req, HTTPServerResponse res) {
        res.writeBody(import("three-license.txt"), "text/plain");
    });
    return router;
}
void main() {
    DesktopSettings settings;
    settings.title = "Neko Assembly Viewer";
    settings.port = 18781;
    (new DesktopApplication(settings, &createRouter)).run();
}
