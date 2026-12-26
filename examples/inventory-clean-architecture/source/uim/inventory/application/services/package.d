module uim.inventory.application.services;

import uim.inventory.application.dtos : ProductView, InventorySummary;
import uim.inventory.domain.exceptions : DomainException;
import vibe.webview.i18n;

/// Application-wide localization service (English / German).
///
/// Built on the vibe-desktop `DesktopTranslations` registry, which uses
/// uim-foundation catalogs. The application texts are Java `.properties`
/// files embedded at compile time and parsed by the uim-framework loader.
final class LocalizationService {
    private DesktopTranslations translations;

    this() {
        translations = new DesktopTranslations(DesktopLanguage.english);
        translations.importFile(DesktopLanguage.english, "messages_en.properties",
            cast(const(ubyte)[]) import("i18n/messages_en.properties"));
        translations.importFile(DesktopLanguage.german, "messages_de.properties",
            cast(const(ubyte)[]) import("i18n/messages_de.properties"));
    }

    string t(string key, DesktopLanguage language, string[string] parameters = null) {
        return translations.translate(key, language, parameters);
    }

    string plural(string key, DesktopLanguage language, long count) {
        return translations.plural(key, language, count);
    }

    /// Localized text of a business exception.
    string error(DomainException e, DesktopLanguage language) {
        string[string] parameters;
        foreach (k, v; e.parameters) parameters[k] = v;
        return t(e.messageKey, language, parameters);
    }

    /// "€1,234.50" (en) / "1.234,50 €" (de).
    string money(long cents, string currency, DesktopLanguage language) {
        import std.conv : to;
        import std.format : format;
        auto symbol = currency == "EUR" ? "€" : currency;
        auto whole = translations.number(cents / 100, language);
        auto fraction = format("%02d", cents % 100);
        return language == DesktopLanguage.german
            ? whole ~ "," ~ fraction ~ " " ~ symbol
            : symbol ~ whole ~ "." ~ fraction;
    }

    string number(long value, DesktopLanguage language) {
        return translations.number(value, language);
    }

    /// Frontend catalog (raw patterns) for client-side messages.
    auto catalog(DesktopLanguage language) { return translations.catalogJson(language); }

    /// Missing German keys compared with English (should be empty).
    string[] missingKeys(DesktopLanguage language) { return translations.coverage(language).missing; }
}

unittest {
    auto l10n = new LocalizationService;
    assert(l10n.missingKeys(DesktopLanguage.german).length == 0);
    assert(l10n.money(123450, "EUR", DesktopLanguage.german) == "1.234,50 €");
    assert(l10n.money(123450, "EUR", DesktopLanguage.english) == "€1,234.50");
    assert(l10n.t("app.title", DesktopLanguage.german) == "Lagerverwaltung");
    assert(l10n.error(new DomainException("error.sku.duplicate", ["sku": "AB"]), DesktopLanguage.german)
        == "Die Artikelnummer AB existiert bereits.");
}
