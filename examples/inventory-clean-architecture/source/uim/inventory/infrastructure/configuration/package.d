module uim.inventory.infrastructure.configuration;

import vibe.webview : DesktopSettings, DesktopLanguage, parseDesktopLanguage;
import std.json : JSONValue, JSONType, parseJSON;

/// Storage adapter selected at startup.
enum StorageKind : string { memory = "memory", filesystem = "filesystem" }

/// Type-safe application configuration.
/// Precedence: embedded `config/default.json` → optional file named by
/// INVENTORY_CONFIG → environment variables (highest priority).
struct AppConfig {
    DesktopSettings desktop;
    StorageKind storage = StorageKind.memory;
    string dataPath = "data/inventory.json";
    bool seedDemoData = true;

    /// Parse a JSON document: `{ "desktop": {...}, "storage": ..., ... }`.
    static AppConfig fromJson(string text) {
        import std.conv : to;
        auto doc = parseJSON(text);
        AppConfig c;
        if (auto d = "desktop" in doc.object) c.desktop = DesktopSettings.fromJson(d.toString);
        if (auto s = "storage" in doc.object) c.storage = s.str.to!StorageKind;
        if (auto p = "dataPath" in doc.object) c.dataPath = p.str;
        if (auto s = "seedDemoData" in doc.object) {
            if (s.type != JSONType.true_ && s.type != JSONType.false_)
                throw new Exception("seedDemoData must be boolean");
            c.seedDemoData = s.type == JSONType.true_;
        }
        c.validate();
        return c;
    }

    /// Apply environment overrides: VIBE_DESKTOP_* (see DesktopSettings),
    /// INVENTORY_STORAGE, INVENTORY_DATA_PATH, INVENTORY_SEED.
    AppConfig withEnvironment() const {
        import std.conv : to;
        import std.process : environment;
        AppConfig c = this;
        c.desktop = desktop.withEnvironment();
        auto storage = environment.get("INVENTORY_STORAGE", "");
        if (storage.length) c.storage = storage.to!StorageKind;
        auto path = environment.get("INVENTORY_DATA_PATH", "");
        if (path.length) c.dataPath = path;
        auto seed = environment.get("INVENTORY_SEED", "");
        if (seed.length) c.seedDemoData = seed == "1" || seed == "true";
        c.validate();
        return c;
    }

    void validate() const {
        desktop.validate();
        if (storage == StorageKind.filesystem && !dataPath.length)
            throw new Exception("dataPath required for filesystem storage");
    }

    /// Load the effective configuration.
    static AppConfig load() {
        import std.file : exists, readText;
        import std.process : environment;
        auto c = fromJson(import("default.json"));
        auto file = environment.get("INVENTORY_CONFIG", "");
        if (file.length) {
            if (!exists(file)) throw new Exception("INVENTORY_CONFIG file not found: " ~ file);
            c = fromJson(readText(file));
        }
        return c.withEnvironment();
    }
}

unittest {
    import std.exception : assertThrown;
    auto c = AppConfig.fromJson(`{"desktop":{"port":18999,"language":"de"},"storage":"filesystem"}`);
    assert(c.desktop.port == 18999 && c.desktop.language == DesktopLanguage.german);
    assert(c.storage == StorageKind.filesystem);
    assertThrown(AppConfig.fromJson(`{"storage":"mongo"}`));
    assertThrown(AppConfig.fromJson(`{"seedDemoData":"yes"}`));
}
