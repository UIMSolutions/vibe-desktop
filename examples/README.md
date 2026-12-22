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
| fingerprint-verification | Explicit local fprintd verification (console) | Trusted D, manual hardware |
| signature-pad | Local coordinate-only handwritten signature capture | Protected |
| neko-desktop | Tabler, SQLite and hexagonal product CRUD | Protected |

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

Tabler Dashboard and Neko Desktop require Node.js/npm for the initial asset
preparation, automatically invoked by DUB. Their CSS is embedded into the
executable; no npm or node_modules is needed when running the built programs.
