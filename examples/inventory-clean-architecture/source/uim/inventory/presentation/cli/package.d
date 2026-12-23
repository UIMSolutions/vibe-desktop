module uim.inventory.presentation.cli;

import uim.inventory.application.services : LocalizationService;
import uim.inventory.ports.usecases : InventoryUseCases;
import vibe.webview.i18n;
import std.stdio : writeln, writefln;

/// Administrative command line adapter (no GUI, no HTTP):
///
///     inventory --cli list|summary|check-i18n [--lang en|de]
int runCli(string[] args, InventoryUseCases core, LocalizationService l10n, DesktopLanguage fallback) {
    import std.algorithm.searching : countUntil;
    auto lang = fallback;
    auto index = args.countUntil("--lang");
    if (index >= 0 && index + 1 < args.length) lang = parseDesktopLanguage(args[index + 1]);
    auto command = args.length ? args[0] : "help";

    switch (command) {
        case "list":
            writefln("%-10s %-28s %10s %14s  %s", l10n.t("field.sku", lang), l10n.t("field.name", lang),
                l10n.t("field.quantity", lang), l10n.t("field.value", lang), l10n.t("common.status", lang));
            foreach (p; core.listProducts(true))
                writefln("%-10s %-28s %10s %14s  %s", p.sku, p.name, l10n.number(p.quantity, lang),
                    l10n.money(p.valueCents, p.currency, lang), l10n.t("stock." ~ p.stockLevel, lang));
            return 0;
        case "summary":
            auto s = core.summary();
            writeln(l10n.plural("summary.products", lang, s.activeProducts));
            writeln(l10n.plural("summary.lowStock", lang, s.lowStock));
            writeln(l10n.t("summary.totalValue", lang), ": ", l10n.money(s.totalValueCents, s.currency, lang));
            return 0;
        case "check-i18n":
            auto missing = l10n.missingKeys(DesktopLanguage.german);
            if (!missing.length) { writeln(l10n.t("cli.i18n.complete", lang)); return 0; }
            foreach (key; missing) writeln("missing de: ", key);
            return 1;
        default:
            writeln(l10n.t("cli.usage", lang));
            return command == "help" ? 0 : 2;
    }
}
