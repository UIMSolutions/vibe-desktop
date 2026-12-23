/// English and German localization for desktop applications.
///
/// Catalogs, locale fallback, message formatting and number/date formatting
/// come from `uim-foundation:i18n`. Language files in `.properties`, `.po`,
/// `.mo` or `.json` format are imported via the `uim-framework:i18n` loader.
///
/// Thread model: configure a `DesktopTranslations` instance completely
/// (built-ins plus application catalogs) on the thread that uses it, for
/// example inside the router factory on the backend thread. After that it is
/// only read.
module vibe.webview.i18n;

import std.algorithm.searching : startsWith;
import std.array : split;
import std.conv : to;
import std.datetime : Date;
import std.exception : enforce;
import std.json : JSONValue;
import std.string : indexOf, strip, toLower;

import uim.foundation.i18n : Locale, TranslationCatalog, TranslationService,
    MissingTranslation, catalogFromJSON, mergeCatalogs, CatalogConflict,
    compareCatalogs, CatalogDifference, formatInteger, formatDate;

/// Languages supported by vibe-desktop. The value is the ISO 639-1 tag.
enum DesktopLanguage : string {
    english = "en",
    german = "de",
}

/// All supported languages in display order.
immutable DesktopLanguage[] supportedLanguages = [DesktopLanguage.english, DesktopLanguage.german];

/// The uim-foundation locale for a language.
Locale toLocale(DesktopLanguage language) {
    return Locale(cast(string) language);
}

/// Try to map a language tag ("de", "de-CH", "en_US.UTF-8", "German") to a
/// supported language. Returns false for anything else.
bool tryParseDesktopLanguage(string input, out DesktopLanguage result) {
    auto value = input.strip.toLower;
    // POSIX locale forms: de_DE.UTF-8@euro
    foreach (separator; ['.', '@']) {
        auto index = value.indexOf(separator);
        if (index >= 0) value = value[0 .. index];
    }
    foreach (separator; ['-', '_']) {
        auto index = value.indexOf(separator);
        if (index >= 0) value = value[0 .. index];
    }
    switch (value) {
        case "en", "eng", "english":
            result = DesktopLanguage.english;
            return true;
        case "de", "deu", "ger", "german", "deutsch":
            result = DesktopLanguage.german;
            return true;
        default:
            return false;
    }
}

/// Strict variant of `tryParseDesktopLanguage`.
DesktopLanguage parseDesktopLanguage(string input) {
    DesktopLanguage result;
    enforce(tryParseDesktopLanguage(input, result),
        "Unsupported language '" ~ input ~ "' (supported: en, de)");
    return result;
}

/// Choose the best supported language from an HTTP `Accept-Language` header.
/// Entries with q=0 are ignored; ties keep header order.
DesktopLanguage negotiateLanguage(string acceptLanguage,
    DesktopLanguage fallback = DesktopLanguage.english) {
    DesktopLanguage best = fallback;
    double bestQuality = -1;
    size_t entries;
    foreach (entry; acceptLanguage.split(",")) {
        if (++entries > 32) break; // bounded header processing
        auto parts = entry.split(";");
        if (!parts.length) continue;
        double quality = 1.0;
        foreach (parameter; parts[1 .. $]) {
            auto p = parameter.strip;
            if (p.startsWith("q=")) {
                try quality = p[2 .. $].to!double;
                catch (Exception) quality = 0;
            }
        }
        if (!(quality > 0 && quality <= 1)) continue;
        DesktopLanguage candidate;
        if (tryParseDesktopLanguage(parts[0], candidate) && quality > bestQuality) {
            best = candidate;
            bestQuality = quality;
        }
    }
    return best;
}

/// Read the preferred language from the environment.
/// Precedence: VIBE_DESKTOP_LANGUAGE, LC_ALL, LC_MESSAGES, LANG.
DesktopLanguage languageFromEnvironment(DesktopLanguage fallback = DesktopLanguage.english) {
    import std.process : environment;
    foreach (name; ["VIBE_DESKTOP_LANGUAGE", "LC_ALL", "LC_MESSAGES", "LANG"]) {
        auto value = environment.get(name, "");
        if (!value.length) continue;
        DesktopLanguage result;
        if (tryParseDesktopLanguage(value, result)) return result;
        // An explicit but unsupported VIBE_DESKTOP_LANGUAGE is a configuration error.
        if (name == "VIBE_DESKTOP_LANGUAGE")
            throw new Exception("VIBE_DESKTOP_LANGUAGE must be 'en' or 'de'");
    }
    return fallback;
}

/// Built-in English texts used by the library and shared UI vocabulary.
enum builtinEnglishCatalog = `{
  "desktop.request.denied": "Request denied",
  "desktop.native.failed": "Native operation failed",
  "desktop.queue.unavailable": "Backend queue unavailable",
  "desktop.language": "Language",
  "desktop.language.en": "English",
  "desktop.language.de": "German",
  "common.save": "Save",
  "common.cancel": "Cancel",
  "common.delete": "Delete",
  "common.edit": "Edit",
  "common.create": "Create",
  "common.search": "Search",
  "common.close": "Close",
  "common.refresh": "Refresh",
  "common.loading": "Loading…",
  "common.yes": "Yes",
  "common.no": "No",
  "common.error": "Error",
  "common.status": "Status",
  "common.actions": "Actions",
  "common.name": "Name",
  "common.description": "Description",
  "common.items.one": "{count} item",
  "common.items.other": "{count} items"
}`;

/// Built-in German texts (same keys as `builtinEnglishCatalog`).
enum builtinGermanCatalog = `{
  "desktop.request.denied": "Anfrage abgelehnt",
  "desktop.native.failed": "Native Operation fehlgeschlagen",
  "desktop.queue.unavailable": "Backend-Warteschlange nicht verfügbar",
  "desktop.language": "Sprache",
  "desktop.language.en": "Englisch",
  "desktop.language.de": "Deutsch",
  "common.save": "Speichern",
  "common.cancel": "Abbrechen",
  "common.delete": "Löschen",
  "common.edit": "Bearbeiten",
  "common.create": "Anlegen",
  "common.search": "Suchen",
  "common.close": "Schließen",
  "common.refresh": "Aktualisieren",
  "common.loading": "Wird geladen…",
  "common.yes": "Ja",
  "common.no": "Nein",
  "common.error": "Fehler",
  "common.status": "Status",
  "common.actions": "Aktionen",
  "common.name": "Name",
  "common.description": "Beschreibung",
  "common.items.one": "{count} Eintrag",
  "common.items.other": "{count} Einträge"
}`;

/// Translation registry for English and German with English fallback.
final class DesktopTranslations {
    private TranslationCatalog[DesktopLanguage] layers;
    private TranslationService service;
    private DesktopLanguage fallbackLanguage;

    /// Creates a registry preloaded with the built-in catalogs.
    this(DesktopLanguage fallback = DesktopLanguage.english) {
        fallbackLanguage = fallback;
        layers[DesktopLanguage.english] = catalogFromJSON(toLocale(DesktopLanguage.english), builtinEnglishCatalog);
        layers[DesktopLanguage.german] = catalogFromJSON(toLocale(DesktopLanguage.german), builtinGermanCatalog);
        rebuild();
    }

    /// Fallback language for keys missing in the requested language.
    DesktopLanguage fallback() const { return fallbackLanguage; }

    /// Adds application texts. Later registrations override earlier keys,
    /// including built-ins.
    DesktopTranslations add(DesktopLanguage language, string[string] entries) {
        return addCatalog(TranslationCatalog(toLocale(language), entries));
    }

    /// Adds application texts from a flat JSON object `{ "key": "text" }`.
    DesktopTranslations addJson(DesktopLanguage language, string json) {
        return addCatalog(catalogFromJSON(toLocale(language), json));
    }

    private DesktopTranslations addCatalog(TranslationCatalog catalog) {
        DesktopLanguage language = parseDesktopLanguage(catalog.locale.tag);
        layers[language] = mergeCatalogs([layers[language], catalog], CatalogConflict.preferLater);
        rebuild();
        return this;
    }

    /// Imports a language file through the uim-framework loader.
    /// The format follows from the file extension (.properties, .po, .mo, .json).
    /// Plural messages map their first two forms to `key.one` / `key.other`.
    /// Returns the number of imported keys; keys that are not valid
    /// identifiers (e.g. gettext sentences) are skipped.
    size_t importFile(DesktopLanguage language, string fileName, const(ubyte)[] content) {
        import uim.i18n : loadCatalog;
        auto catalog = loadCatalog(fileName, content, cast(string) language);
        string[string] entries;
        foreach (message; catalog.messages) {
            if (message.context.length || !isPlainKey(message.key)) continue;
            if (message.forms.length >= 2) {
                entries[message.key ~ ".one"] = message.forms[0];
                entries[message.key ~ ".other"] = message.forms[1];
            } else {
                entries[message.key] = message.text;
            }
        }
        if (entries.length) add(language, entries);
        return entries.length;
    }

    /// Imports a language file from disk; see `importFile`.
    size_t importPath(DesktopLanguage language, string path) {
        import std.file : read;
        return importFile(language, path, cast(const(ubyte)[]) read(path));
    }

    private void rebuild() {
        auto next = new TranslationService(toLocale(fallbackLanguage), MissingTranslation.returnKey);
        foreach (language, catalog; layers) next.register(catalog);
        service = next;
    }

    /// Translates a key with named `{parameter}` substitution.
    /// Unknown keys return the key itself.
    string translate(string key, DesktopLanguage language, string[string] parameters = null) {
        return service.translate(key, toLocale(language), parameters);
    }

    /// Short alias for templates: `t("common.save", lang)`.
    alias t = translate;

    /// Plural form selection (`key.one` / `key.other`) with `{count}`.
    string plural(string key, DesktopLanguage language, long count, string[string] parameters = null) {
        return service.translatePlural(key, toLocale(language), count, parameters);
    }

    /// Locale-aware integer: 1,234 (en) / 1.234 (de).
    string number(long value, DesktopLanguage language) const {
        return formatInteger(value, toLocale(language));
    }

    /// Locale-aware date: 12/24/2026 (en) / 24.12.2026 (de).
    string date(Date value, DesktopLanguage language) const {
        return formatDate(value, toLocale(language));
    }

    /// Keys missing in `language` compared with English, for completeness checks.
    CatalogDifference coverage(DesktopLanguage language) {
        return compareCatalogs(layers[DesktopLanguage.english], layers[language]);
    }

    /// The complete resolved catalog of a language as JSON for the frontend.
    /// Missing keys are filled from the fallback language. Values are raw
    /// patterns: `{parameter}` placeholders are substituted by the client.
    JSONValue catalogJson(DesktopLanguage language) {
        string[string] merged;
        foreach (source; [fallbackLanguage, language])
            foreach (key; layers[source].keys) {
                string pattern;
                layers[source].tryGet(key, pattern);
                merged[key] = pattern;
            }
        return JSONValue(merged);
    }
}

private bool isPlainKey(string key) {
    if (!key.length || key.length > 120) return false;
    foreach (c; key)
        if (!(c >= 'a' && c <= 'z' || c >= 'A' && c <= 'Z' || c >= '0' && c <= '9' || c == '_' || c == '.' || c == '-'))
            return false;
    return true;
}

/// Resolve the language of an HTTP request: explicit `lang` query parameter,
/// then `desktop-lang` cookie, then `Accept-Language`, then `fallback`.
DesktopLanguage requestLanguage(string queryLang, string cookieLang, string acceptLanguage,
    DesktopLanguage fallback = DesktopLanguage.english) {
    DesktopLanguage result;
    if (tryParseDesktopLanguage(queryLang, result)) return result;
    if (tryParseDesktopLanguage(cookieLang, result)) return result;
    if (acceptLanguage.length) return negotiateLanguage(acceptLanguage, fallback);
    return fallback;
}

unittest {
    import std.exception : assertThrown;
    assert(parseDesktopLanguage("de") == DesktopLanguage.german);
    assert(parseDesktopLanguage("de_CH.UTF-8") == DesktopLanguage.german);
    assert(parseDesktopLanguage("en-US") == DesktopLanguage.english);
    assert(parseDesktopLanguage("Deutsch") == DesktopLanguage.german);
    assertThrown(parseDesktopLanguage("fr"));
    assertThrown(parseDesktopLanguage(""));

    assert(negotiateLanguage("fr-FR, de;q=0.8, en;q=0.5") == DesktopLanguage.german);
    assert(negotiateLanguage("en-GB,de;q=0.9") == DesktopLanguage.english);
    assert(negotiateLanguage("fr, it", DesktopLanguage.german) == DesktopLanguage.german);
    assert(negotiateLanguage("de;q=0, en;q=0.1") == DesktopLanguage.english);
    assert(negotiateLanguage("de;q=abc", DesktopLanguage.english) == DesktopLanguage.english);

    assert(requestLanguage("de", "en", "en") == DesktopLanguage.german);
    assert(requestLanguage("", "de", "en") == DesktopLanguage.german);
    assert(requestLanguage("xx", "", "de-AT") == DesktopLanguage.german);
    assert(requestLanguage("", "", "") == DesktopLanguage.english);
}

unittest {
    auto i18n = new DesktopTranslations;
    assert(i18n.translate("common.save", DesktopLanguage.german) == "Speichern");
    assert(i18n.t("common.save", DesktopLanguage.english) == "Save");
    assert(i18n.translate("unknown.key", DesktopLanguage.german) == "unknown.key");
    assert(i18n.plural("common.items", DesktopLanguage.german, 1) == "1 Eintrag");
    assert(i18n.plural("common.items", DesktopLanguage.german, 3) == "3 Einträge");
    assert(i18n.plural("common.items", DesktopLanguage.english, 0) == "0 items");
    assert(i18n.coverage(DesktopLanguage.german).missing.length == 0);

    i18n.add(DesktopLanguage.english, ["app.greeting": "Hello {name}", "common.save": "Store"]);
    i18n.addJson(DesktopLanguage.german, `{"app.greeting":"Hallo {name}"}`);
    assert(i18n.translate("app.greeting", DesktopLanguage.german, ["name": "Anna"]) == "Hallo Anna");
    assert(i18n.translate("common.save", DesktopLanguage.english) == "Store");
    // English-only key falls back for German.
    i18n.add(DesktopLanguage.english, ["app.only.en": "Only English"]);
    assert(i18n.translate("app.only.en", DesktopLanguage.german) == "Only English");
    assert(i18n.coverage(DesktopLanguage.german).missing == ["app.only.en"]);
    auto json = i18n.catalogJson(DesktopLanguage.german);
    assert(json["common.cancel"].str == "Abbrechen");
    assert(json["app.only.en"].str == "Only English");
    assert(json["app.greeting"].str == "Hallo {name}");

    assert(i18n.number(1234567, DesktopLanguage.german) == "1.234.567");
    assert(i18n.number(1234567, DesktopLanguage.english) == "1,234,567");
    assert(i18n.date(Date(2026, 12, 24), DesktopLanguage.german) == "24.12.2026");
    assert(i18n.date(Date(2026, 12, 24), DesktopLanguage.english) == "12/24/2026");
}

unittest {
    // uim-framework loader: Java .properties file.
    auto i18n = new DesktopTranslations;
    auto properties = "app.title=Produktverwaltung\napp.welcome=Willkommen {name}\n";
    auto count = i18n.importFile(DesktopLanguage.german, "messages_de.properties",
        cast(const(ubyte)[]) properties);
    assert(count == 2);
    assert(i18n.translate("app.title", DesktopLanguage.german) == "Produktverwaltung");
    assert(i18n.translate("app.welcome", DesktopLanguage.german, ["name": "Max"]) == "Willkommen Max");
}
