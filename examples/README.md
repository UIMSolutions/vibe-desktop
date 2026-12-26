# Desktop examples

All examples are independent DUB packages. On Linux, DUB automatically builds
and links the private native Webview archive. Install the system dependencies
listed in the root README; no custom shared library or linker environment
variables are needed.

| Example | Demonstrates | Security mode |
| --- | --- | --- |
| hello | REST, synchronous and asynchronous native bridge | Compatibility |
| standalone | Calculator with native D arithmetic, no HTTP server | Trusted local HTML |
| protected-rest | Product catalog, session token, rejected unauthenticated API call | Protected |
| clipboard | Native GTK clipboard read/write with explicit capabilities | Trusted local HTML |
| dispatcher | Worker enqueue and manual GUI-thread pumping | Trusted local HTML |
| tabler-dashboard | Local Tabler CSS and protected metrics API | Protected |
| product-management | In-memory product CRUD | Protected |
| sqlite-notes | Local SQLite persistence | Trusted local HTML |
| offline-application | Local text file | Trusted local HTML |
| websocket-monitor | WebSocket echo | Compatibility |
| master-detail | Product list and details | Trusted local HTML |
| transport-management | Simulated workflow | Protected |
| hexagonal-application | Domain and repository ports | Protected |
| signature-pad | Local coordinate-only handwritten signature capture | Protected |
| fingerprint-verification | Explicit local fprintd verification (console) | Trusted D, manual hardware |
| neko-desktop | Tabler, SQLite and hexagonal product CRUD | Protected |
| inventory-clean-architecture | Clean hexagonal reference app (EN/DE): Tabler + Diet, REST, CLI, memory/filesystem repositories, uim-framework `.properties` catalogs | Protected |
| i18n-basics | English/German switch, plurals, number/date formatting, Accept-Language negotiation | Protected |
| service-desk | Bilingual ticket workflow: state machine, SLA domain service, localized errors | Protected |

Run from the repository root, for example:

    cd examples/protected-rest
    dub run --compiler=ldc2

The protected example uses port 18768, the hello example 18765. All examples marked Protected use the HTTP security middleware and native navigation guard. The other native bridge examples must never load untrusted content
or navigate to remote pages. The dispatcher example is intentionally manual:
automatic event-loop scheduling and async result futures are not implemented.
The clipboard example is Linux-specific; it reads/writes the actual desktop
clipboard. SQLite Notes and Neko Desktop persist local data; other examples use memory or a local text file. See [business examples](business-examples.md) and [Neko Desktop](neko-desktop/README.md) for dependencies.
The protected token lives only in memory after removing the URL fragment;
restart the application after a page reload.

CI compiles all packages. Separate GUI integration tests exercise the
underlying features; the interactive examples themselves require manual
runtime testing.

Tabler Dashboard, Neko Desktop and Inventory require Node.js/npm for the initial asset
preparation, automatically invoked by DUB. Their CSS is embedded into the
executable; no npm or node_modules is needed when running the built programs.

## Languages (English / German)

The examples inventory-clean-architecture, i18n-basics and service-desk are fully
bilingual. They start in the language from `VIBE_DESKTOP_LANGUAGE`, `LC_ALL`,
`LC_MESSAGES` or `LANG`, and users can switch at runtime. See
[docs/i18n.md](../docs/i18n.md). Ports: inventory 18790, i18n-basics 18791,
service-desk 18792.

    VIBE_DESKTOP_LANGUAGE=de dub run --compiler=ldc2
