# vibe-webview / vibe-desktop 0.5.0 (Linux release candidate)

D library for building **local desktop applications** with a
[vibe.d](https://vibed.org) ≥ 0.10.7 backend and a web frontend rendered in a
native [webview](https://github.com/webview/webview) 0.12.0 window.
Frontends are typically styled with [Tabler](https://tabler.io).

| | |
| --- | --- |
| DUB package | `vibe-webview` (namespace `vibe.desktop`, legacy namespace `vibe.webview`) |
| Dependencies | `vibe-d` ≥ 0.10.7, `uim-foundation` ~> 0.2.0, `uim-framework` ~> 26.12.3 |
| UI languages | English and German (`vibe.desktop.i18n`) |
| Platforms | Linux (verified); Windows/macOS link paths exist but are unverified |
| License | Apache-2.0 |

Further documentation:

- [uml.md](uml.md): component, class, sequence and state diagrams
- [NAFv4.md](NAFv4.md): architecture description using NATO Architecture Framework v4 viewpoints
- [docs/i18n.md](docs/i18n.md): localization guide (English/German)
- [docs/](docs/): feature guides (protected mode, widgets, graphics, PDF viewer, signatures, …)
- [examples/README.md](examples/README.md): catalog of the example applications
- [CHANGELOG.md](CHANGELOG.md)

## Contents

1. [Quick start](#quick-start)
2. [Build](#build-linux-first)
3. [Architecture](#architecture)
4. [Localization (English / German)](#localization-english--german)
5. [Configuration](#configuration)
6. [Clean hexagonal application layout](#clean-hexagonal-application-layout)
7. [Security and limitations](#security-and-limitations)
8. [Examples](#examples)
9. [Kurzfassung auf Deutsch](#kurzfassung-auf-deutsch)

## Quick start

```d
import vibe.desktop;
import vibe.http.router : URLRouter;

URLRouter createRouter() {          // runs on the backend thread
    auto router = new URLRouter;
    router.get("/", (req, res) {
        res.writeBody("<h1>Desktop application</h1>", "text/html");
    });
    return router;
}

void main() {
    DesktopSettings settings;
    settings.title = "My desktop application";
    settings = settings.withEnvironment(); // VIBE_DESKTOP_* and LANG override defaults
    new DesktopApplication(settings, &createRouter).run();
}
```

New applications should use `import vibe.desktop;`. The DUB package keeps the
name `vibe-webview` during the compatibility stage; see the
[migration guide](docs/desktop-migration.md).

## Build (Linux first)

Install DUB, DMD or LDC and the native development tools. On Debian/Ubuntu:

    sudo apt install g++ git python3 util-linux pkg-config libgtk-3-dev libwebkit2gtk-4.1-dev libssl-dev zlib1g-dev

    dub test --compiler=ldc2
    dub test --compiler=dmd

The Linux DUB pre-generation hook fetches Webview 0.12.0 into
`.dub/native-linux/webview` on the first build, applies the guarded GTK sizing
fix and compiles Webview, navigation and clipboard into
`.dub/native-linux/libvibe_webview_native.a`. Later builds reuse the archive
while the sources and toolchain are unchanged. You do not need a system-installed
libwebview, `LIBRARY_PATH` or `LD_LIBRARY_PATH`. GTK/WebKitGTK remain system
dependencies. The first dependency resolution needs internet access; after that,
the native build can reuse a downloaded checkout offline. Linux native
compilation currently targets the host architecture.

    cd examples/hello
    dub run --compiler=ldc2

## Architecture

```
┌──────────────────────── process ─────────────────────────┐
│ main thread (GUI)                 backend thread (D)      │
│ ┌──────────────┐  navigate   ┌──────────────────────────┐ │
│ │ WebView      │────────────▶│ vibe.d event loop        │ │
│ │ (GTK/WebKit) │  HTTP 127.0.0.1  URLRouter (factory)    │ │
│ │              │◀────────────│ RequestPolicy (protected)│ │
│ │ JS bridge ───┼── Mailbox ─▶│ async handlers (bounded) │ │
│ └──────────────┘ webview_return                         │ │
└───────────────────────────────────────────────────────────┘
```

- The **GUI** runs on the process main thread. The **HTTP server** runs on a
  dedicated D thread with its own vibe.d event loop. A startup semaphore stops
  navigation until the server is listening.
- The **router factory** runs on the backend thread: construct all
  thread-local state (repositories, services, translations) inside it.
- The **JSON bridge** runs synchronously on the GUI thread, so use it only for
  short operations. Use same-origin REST/WebSocket for backend work.
- **Async handlers** (`bindAsync`, `bindCancellableAsync`) go into a
  fixed-size FIFO mailbox (default 256). The backend polls every 20 ms and
  drains at most 16 jobs per tick without overlapping batches. Results are
  sent back with `webview_return`. These limits count work; they are not time
  deadlines.
- **Shutdown**: `BackendCancellationToken.isCancellationRequested` becomes
  true when the GUI loop ends and before the backend thread is joined. Pending
  jobs are discarded. If the backend event loop exits unexpectedly, the mailbox
  closes, the GUI is asked to terminate, and the caller receives a D exception
  after the join.
- `DesktopApplication` owns its WebView and event loop. Callbacks must call
  `terminate()` to request exit, not `close()` or `run()`.

Detailed diagrams: [uml.md](uml.md). Architecture viewpoints: [NAFv4.md](NAFv4.md).

### Module overview

| Module | Responsibility |
| --- | --- |
| `vibe.desktop` / `vibe.webview` | `DesktopApplication`, `DesktopSettings`, `WebView`, async bridge, cancellation |
| `vibe.desktop.i18n` | English/German translations, language negotiation, number/date formatting |
| `vibe.webview.security` | Session token, Host/Origin policy, CSP (protected mode) |
| `vibe.webview.queue` | Bounded FIFO mailbox between GUI and backend |
| `vibe.desktop.resources` | Embedded resource registry, MIME types, router mounting |
| `vibe.desktop.capabilities`, `clipboard`, `dispatcher` | Explicit desktop capabilities, GTK clipboard, manual GUI dispatcher |
| `vibe.desktop.widgets`, `chart*` | Tabler widgets, Chart.js builders and export |
| `vibe.desktop.graphics.*` | Scene graph, models, assemblies, measurements, tolerances |
| `vibe.desktop.document_viewer`, `signature`, `biometrics` | Document preview, signature capture, biometric approval ports |

### Use of uim-foundation and uim-framework

| Library | Used for |
| --- | --- |
| `uim-foundation:i18n` | `Locale`, `TranslationCatalog`, `TranslationService` (locale fallback), `formatMessage` (named `{parameter}` substitution), CLDR-style plural categories, `formatInteger`/`formatDate` |
| `uim-framework:i18n` | `loadCatalog`: importing `.properties`, `.po`, `.mo` and `.json` language files into `DesktopTranslations` |

## Localization (English / German)

`vibe.desktop.i18n` provides a ready-to-use translation registry with built-in
English and German texts for library messages and common UI vocabulary
(`common.save`, `common.cancel`, …). Applications add their own catalogs on top.

```d
import vibe.desktop.i18n;

auto i18n = new DesktopTranslations(DesktopLanguage.english); // fallback language
i18n.addJson(DesktopLanguage.german, `{"app.greeting": "Hallo {name}!"}`);
i18n.importPath(DesktopLanguage.german, "config/i18n/messages_de.properties"); // uim-framework loader

i18n.translate("app.greeting", DesktopLanguage.german, ["name": "Anna"]); // "Hallo Anna!"
i18n.plural("common.items", DesktopLanguage.german, 3);                  // "3 Einträge"
i18n.number(1234567, DesktopLanguage.german);                            // "1.234.567"
i18n.date(Date(2026, 12, 24), DesktopLanguage.english);                  // "12/24/2026"
i18n.coverage(DesktopLanguage.german).missing;                           // keys without German text
i18n.catalogJson(DesktopLanguage.german);                                // frontend catalog
```

How the language is chosen:

| Situation | Function | Precedence |
| --- | --- | --- |
| Process start | `languageFromEnvironment`, `DesktopSettings.withEnvironment` | `VIBE_DESKTOP_LANGUAGE` → `LC_ALL` → `LC_MESSAGES` → `LANG` → settings |
| HTTP request | `requestLanguage(query, header, acceptLanguage, fallback)` | `?lang=` → `X-Desktop-Language` → `Accept-Language` → fallback |
| Settings file | `DesktopSettings.fromJson` | `"language": "en"` or `"de"` (also `de-CH`, `de_DE.UTF-8`, …) |

In protected mode, the "request denied" response is localized from
`DesktopSettings.language`. Read the full guide in [docs/i18n.md](docs/i18n.md).

## Configuration

`DesktopSettings` can be set in D code or loaded from JSON
(`DesktopSettings.fromFile` / `fromJson`). Values from the environment have
the highest precedence (`withEnvironment()`).

```json
{
  "title": "Inventory",
  "port": 18790,
  "language": "de",
  "protectedMode": true,
  "backendQueueCapacity": 256,
  "backendBatchSize": 16,
  "backendPollIntervalMs": 20
}
```

| Environment variable | Field |
| --- | --- |
| `VIBE_DESKTOP_TITLE` | `title` |
| `VIBE_DESKTOP_PORT` | `port` (1–65535) |
| `VIBE_DESKTOP_LANGUAGE`, `LC_ALL`, `LC_MESSAGES`, `LANG` | `language` |

Validation rules: queue capacity 1–4096; batch size 1–256 and no larger than
the capacity; polling interval 5–1000 ms; debug mode is not allowed in
protected mode; language must be `en` or `de`. Invalid settings are rejected
before the native window is created.

A shutdown-aware handler checks the token between bounded units of work:

```d
import vibe.desktop : BackendCancellationToken;
import std.json : JSONValue;

JSONValue processWork(JSONValue args, BackendCancellationToken token) {
    if (token.isCancellationRequested) return JSONValue(null);
    return args;
}
// app.bindCancellableAsync("processWork", &processWork); // compatibility mode only
```

## Clean hexagonal application layout

Applications built on vibe-desktop should follow the clean hexagonal layout
shown in [examples/inventory-clean-architecture](examples/inventory-clean-architecture/README.md):

```
config/                 default.json, i18n/messages_{en,de}.properties
views/                  Diet templates (Tabler)
assets/                 app.js, app.css
data/                   runtime data (filesystem repository)
source/uim/<app>/
  domain/               entities, types, enumerations, services, exceptions
  application/          usecases (interactors), services, dtos
  ports/                usecases (driving), repositories (driven)
  infrastructure/       configuration, logging, monitoring
  persistence/          repositories (memory, filesystem), mappers, records
  presentation/         http (REST), web (Diet pages), cli
source/app.d            composition root
```

Rules:

- The domain and application layers never import vibe.d or the webview.
- Business exceptions carry a **translation key** and parameters. Only
  presentation adapters turn them into localized text.
- The DTOs that use cases return contain no language. Presentation formats
  money, numbers, dates and status labels for each request's language.

## Security and limitations

`DesktopApplication` uses protected mode by default on Linux: a per-session
token, Host/Origin checks, a restrictive CSP, a native navigation guard, and no
native JavaScript bindings or WebSocket upgrades. See
[protected mode](docs/protected-mode.md). Trusted embedded HTML and
compatibility mode do not give this protection, so never load untrusted pages
with native bindings. Protected mode is not an OS sandbox and does not defend
against hostile local processes. Authenticated WebSocket upgrades and bounded
shutdown are still open. Backend failure notification is cooperative:
exceptions that the HTTP framework handles internally are not fatal loop
failures. Choose an unused loopback port and do not share thread-local objects.

Linux CI runs DMD and LDC unit tests, downstream builds, all example builds,
Neko domain/SQLite tests, and GUI, protected HTTP/browser, clipboard and
dispatcher integration tests. This is not a production security certification.
Windows/macOS and interactive runtime tests for every example are not verified.

## Examples

See [examples/README.md](examples/README.md) for the full catalog. New in this release:

| Example | Demonstrates |
| --- | --- |
| [inventory-clean-architecture](examples/inventory-clean-architecture/README.md) | Full clean hexagonal layout, Tabler + Diet, REST, CLI, memory/filesystem repositories, `.properties` catalogs via uim-framework, headless router tests |
| [i18n-basics](examples/i18n-basics/) | Language switch, plurals, number/date formatting, Accept-Language negotiation, frontend catalog |
| [service-desk](examples/service-desk/) | Hexagonal ticket workflow with a state machine and an SLA domain service, localized errors |

## Kurzfassung auf Deutsch

vibe-desktop ist eine D-Bibliothek für lokale Desktop-Anwendungen: ein
vibe.d-Backend läuft auf einem eigenen Thread und liefert die
Weboberfläche (typischerweise mit Tabler) an ein natives Webview-Fenster.

- **Sprachen:** Englisch und Deutsch über `vibe.desktop.i18n`
  (`DesktopTranslations`, `DesktopLanguage`). Die Kataloge kommen aus
  uim-foundation; `.properties`/`.po`/`.mo`-Dateien werden mit uim-framework
  importiert. Die Sprache wird aus `VIBE_DESKTOP_LANGUAGE`/`LANG`, dem
  Einstellungsfeld `"language"` oder pro Anfrage aus `?lang=`,
  `X-Desktop-Language` und `Accept-Language` bestimmt.
- **Architektur:** saubere hexagonale Schichten (Domain, Application, Ports,
  Infrastructure, Persistence, Presentation). Das Referenzbeispiel ist
  `examples/inventory-clean-architecture`.
- **Sicherheit:** Der geschützte Modus (Sitzungstoken, Host/Origin-Prüfung, CSP,
  Navigationsschutz) ist unter Linux standardmäßig aktiv.
- **Dokumentation:** [uml.md](uml.md) (Diagramme) und [NAFv4.md](NAFv4.md)
  (NAF-v4-Architekturbeschreibung).
