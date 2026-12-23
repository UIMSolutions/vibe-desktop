# NAF v4 architecture description: vibe-desktop

This document describes vibe-desktop (DUB package `vibe-webview`) using the
viewpoints of the **NATO Architecture Framework version 4 (NAFv4)**. Only the
viewpoints that are meaningful for a software library and its reference
applications are filled in. The other viewpoints are listed as *not
applicable* so the grid stays complete.

| Meta-data | Value |
| --- | --- |
| Architecture name | vibe-desktop: local desktop applications with D/vibe.d and native webview |
| Version | 0.5.0 (Linux release candidate) |
| Status | Draft / as-built |
| Date | 2026-12-23 |
| Scope | Library `vibe.desktop` / `vibe.webview`, localization, reference examples |
| Languages supported | English (`en`), German (`de`) |
| Related | [README.md](README.md), [uml.md](uml.md), [docs/](docs/) |

## NAFv4 grid overview

| Subject ↓ / Aspect → | Taxonomy | Structure | Connectivity | Processes | States | Sequences | Information | Constraints |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| **Concepts (C)** | [C1](#c1-capability-taxonomy) | [C2](#c2-enterprise-vision) | [C3](#c3-capability-dependencies) | [C4](#c4-standard-processes) | – | – | [C7](#c7-performance-parameters) | [C8](#c8-planning-assumptions) |
| **Service specifications (S)** | [S1](#s1-service-taxonomy) | [S2](#s2-service-structure) | [S3](#s3-service-interfaces) | [S4](#s4-service-functions) | [S5](#s5-service-states) | – | – | [S8](#s8-service-policy) |
| **Logical specifications (L)** | [L1](#l1-node-types) | [L2](#l2-logical-scenario) | [L3](#l3-node-interactions) | [L4](#l4-logical-activities) | [L5](#l5-logical-states) | [L6](#l6-logical-sequence) | [L7](#l7-logical-data-model) | [L8](#l8-logical-constraints) |
| **Physical resource specifications (P)** | [P1](#p1-resource-types) | [P2](#p2-resource-structure) | [P3](#p3-resource-connectivity) | [P4](#p4-resource-functions) | [P5](#p5-resource-states) | [P6](#p6-resource-sequence) | [P7](#p7-data-model) | [P8](#p8-resource-constraints) |
| **Architecture meta-data (A)** | [A1](#a1-meta-data-definitions) | [A2](#a2-architecture-products) | [A3](#a3-architecture-correspondence) | [A4](#a4-methodology-used) | [A5](#a5-architecture-status) | [A6](#a6-architecture-versions) | [A7](#a7-architecture-compliance) | [A8](#a8-standards) |

---

## Concepts

### C1 Capability taxonomy

| ID | Capability | Sub-capabilities |
| --- | --- | --- |
| CAP-1 | Host a local web UI in a native window | Window lifecycle, navigation, sizing, title |
| CAP-2 | Run a business backend in-process | vibe.d HTTP on loopback, router factory, thread separation |
| CAP-3 | Protect the local UI channel | Session token, Host/Origin checks, CSP, navigation guard |
| CAP-4 | Bridge JavaScript to native code | Synchronous binding, bounded async binding, cancellation |
| CAP-5 | Localize the user interface | English/German catalogs, negotiation, plurals, number/date formatting, catalog import |
| CAP-6 | Present business data | Tabler widgets, charts, graphics/scene graph, document and PDF viewer |
| CAP-7 | Capture trusted user input | Signature capture, biometric approval ports, document marks |
| CAP-8 | Structure applications cleanly | Hexagonal layers, ports, adapters, composition root |
| CAP-9 | Configure and operate | JSON settings, environment overrides, logging, request metrics |

### C2 Enterprise vision

Teams that build line-of-business tools in D get **one** technology stack for
web and desktop. The same vibe.d routers, Diet templates, Tabler UI and domain
code run as a web service or as an offline desktop application. Every
application works in English and German from the start, and the domain stays
independent of UI technology and language.

Goals: offline capability, small attack surface on the workstation, reuse of
uim-foundation and uim-framework, testable business logic, and bilingual
user experience.

### C3 Capability dependencies

```mermaid
flowchart LR
    CAP1[CAP-1 Native window] --> CAP2[CAP-2 Backend]
    CAP3[CAP-3 Protection] --> CAP1
    CAP3 --> CAP2
    CAP4[CAP-4 Bridge] --> CAP1
    CAP4 --> CAP2
    CAP5[CAP-5 Localization] --> CAP9[CAP-9 Configuration]
    CAP6[CAP-6 Presentation] --> CAP2
    CAP6 --> CAP5
    CAP7[CAP-7 Capture] --> CAP3
    CAP8[CAP-8 Clean structure] --> CAP2
    CAP8 --> CAP5
```

### C4 Standard processes

| Process | Steps |
| --- | --- |
| Start application | Load settings (defaults → file → environment) → validate → start backend → wait for readiness → navigate with token |
| Serve request | Security headers → policy check → resolve language → router → use case → localized response |
| Change language | User selects EN/DE → page reloads with `?lang=` or re-labels from catalog → subsequent API calls send `X-Desktop-Language` |
| Shut down | Window closed → cancellation → mailbox closed → event loop exits → join → native destroy |
| Add a translation | Add key to `messages_en` and `messages_de` → `coverage(de).missing` empty (unit test / `--cli check-i18n`) |

### C7 Performance parameters

| Parameter | Default | Bounds |
| --- | --- | --- |
| Backend queue capacity | 256 jobs | 1–4096 |
| Batch size per tick | 16 jobs | 1–256, ≤ capacity |
| Poll interval | 20 ms | 5–1000 ms |
| Translation catalog | – | ≤ 10,000 keys, ≤ 1 MiB text per catalog (uim-foundation) |
| Accept-Language parsing | – | ≤ 32 entries per header |
| REST request body (examples) | – | ≤ 64 KiB (inventory), ≤ 16 KiB (service desk) |

### C8 Planning assumptions

- Linux workstation with GTK3 and WebKitGTK 4.1. Windows/macOS come later.
- A single user per process. No hostile local processes are in the threat model.
- Two UI languages (en, de). More languages need a formatting profile in
  uim-foundation and a `DesktopLanguage` member.
- Example data is local and unencrypted.

---

## Service specifications

### S1 Service taxonomy

| Service | Kind | Provided by |
| --- | --- | --- |
| Desktop hosting service | Technical | `DesktopApplication` |
| Window service | Technical | `WebView` |
| Request protection service | Security | `RequestPolicy`, CSP, native navigation guard |
| Native bridge service | Technical | `bind`, `bindAsync`, `bindCancellableAsync` |
| Translation service | Application support | `DesktopTranslations` |
| Language negotiation service | Application support | `requestLanguage`, `negotiateLanguage`, `languageFromEnvironment` |
| Resource service | Technical | `ResourceRegistry`, `mountResources` |
| Inventory service (example) | Business | `InventoryUseCases` |
| Ticket service (example) | Business | `TicketUseCases` |

### S2 Service structure

```mermaid
flowchart TB
    Hosting[Desktop hosting] --> Window[Window]
    Hosting --> Protection[Request protection]
    Hosting --> Bridge[Native bridge]
    Hosting --> Translation[Translation]
    Translation --> Negotiation[Language negotiation]
    Business["Business services<br/>(Inventory, Tickets)"] --> Translation
    Business --> Resource[Resource]
```

### S3 Service interfaces

| Interface | Operations | Protocol |
| --- | --- | --- |
| Hosting API | `new DesktopApplication(settings, factory)`, `run()` | D API |
| Translation API | `translate`, `plural`, `number`, `date`, `coverage`, `catalogJson`, `addJson`, `importFile` | D API |
| Inventory REST | `GET /api/products`, `GET /api/products/:id`, `POST /api/products`, `POST /api/products/:id/stock`, `POST /api/products/:id/archive`, `GET /api/summary`, `GET /api/i18n`, `GET /api/metrics` | HTTP/JSON on loopback |
| Ticket REST | `GET /api/config`, `GET /api/tickets`, `POST /api/tickets`, `POST /api/tickets/:number/{start,resolve,reopen,close}` | HTTP/JSON on loopback |
| Inventory CLI | `--cli list \| summary \| check-i18n [--lang en\|de]` | Command line |
| Language header | `X-Desktop-Language: en\|de`, query `?lang=`, `Accept-Language` | HTTP |

### S4 Service functions

| Service | Functions |
| --- | --- |
| Translation | Layered catalogs (built-in → application), English fallback, named parameters, plural `one/other`, locale number/date formatting, completeness check, import of `.properties/.po/.mo/.json` |
| Protection | Token generation (32 bytes from `/dev/urandom`), constant-time comparison, Host/Origin/method validation, CSP, localized denial text |
| Inventory | Create product, adjust stock, archive, list, summary, stock valuation |
| Tickets | Open, start, resolve, reopen, close, SLA due date, overdue detection |

### S5 Service states

The desktop hosting service goes through *Configured → Starting → Running →
Stopping → Terminated*, with *Failed* on startup errors. See the
[runtime state diagram](uml.md#desktop-application-runtime).

### S8 Service policy

- Protected mode is on by default. Debug mode is not allowed in protected mode.
- Native bindings are not allowed in protected mode.
- Every user-visible text that a service produces must exist in English **and**
  German. Missing German keys are detected by `coverage()`.
- Business errors are returned as translation keys and localized only at the
  presentation boundary.

---

## Logical specifications

### L1 Node types

| Node | Description |
| --- | --- |
| N1 User | Person who uses the desktop application (English or German speaking) |
| N2 Presentation node | WebView with HTML/JS/CSS (Tabler) |
| N3 Application backend node | vibe.d router with presentation adapters |
| N4 Business core node | Use cases and domain model |
| N5 Persistence node | Repository adapters (memory, filesystem, SQLite) |
| N6 Operating environment | Environment variables, configuration files, OS locale |

### L2 Logical scenario

A warehouse clerk with a German OS locale starts the inventory application.
The language is resolved from `LANG=de_DE.UTF-8` and the UI renders in German.
The clerk books goods out. The domain rejects a booking because stock is too
low, and the clerk sees "Bestand nicht ausreichend: 3 verfügbar, 5 angefordert".
The clerk switches to English, and the same page renders in English. The
administrator runs `inventory --cli summary --lang en` for a report.

### L3 Node interactions

```mermaid
flowchart LR
    N1((N1 User)) -- "UI actions, language choice" --> N2[N2 Presentation]
    N2 -- "REST + token + X-Desktop-Language" --> N3[N3 Backend]
    N3 -- "DTOs" --> N4[N4 Business core]
    N4 -- "entities via ports" --> N5[(N5 Persistence)]
    N6[N6 Environment] -- "settings, LANG" --> N3
    N3 -- "localized JSON / HTML" --> N2
```

| Interaction | Information exchanged |
| --- | --- |
| N1 → N2 | Input, language selection |
| N2 → N3 | Request DTO (JSON), session token, language |
| N3 → N4 | Use case call with language-neutral DTO |
| N4 → N3 | View DTO or `DomainException(key, params)` |
| N3 → N2 | Localized texts, formatted money/numbers/dates |
| N6 → N3 | `DesktopSettings`, `AppConfig`, language |

### L4 Logical activities

```mermaid
flowchart TD
    A[Receive request] --> B{Token valid?}
    B -- no --> X[Respond localized 'request denied']
    B -- yes --> C[Resolve language]
    C --> D[Map request to DTO]
    D --> E[Execute use case]
    E --> F{Domain rule ok?}
    F -- no --> G[Translate exception key] --> H[Respond 4xx JSON]
    F -- yes --> I[Persist via port] --> J[Format view for language] --> K[Respond 2xx JSON]
```

### L5 Logical states

Defined per aggregate. See [Product lifecycle](uml.md#product-lifecycle-inventory)
and [Ticket lifecycle](uml.md#ticket-lifecycle-service-desk).

### L6 Logical sequence

See [uml.md §5](uml.md#5-sequence-protected-request-with-language-negotiation).

### L7 Logical data model

```mermaid
erDiagram
    PRODUCT {
        string id PK
        string sku UK
        string name
        long priceCents
        string currency
        long quantity
        long minimumStock
        string status
    }
    TICKET {
        ulong number PK
        string subject
        string priority
        string status
        string assignee
        string resolution
        datetime createdAt
    }
    TRANSLATION_CATALOG {
        string language PK
        string key PK
        string pattern
    }
    DESKTOP_SETTINGS {
        string title
        ushort port
        string language
        bool protectedMode
        uint backendQueueCapacity
    }
```

### L8 Logical constraints

| ID | Constraint |
| --- | --- |
| LC-1 | SKU: 3–20 characters `A–Z 0–9 -`, unique |
| LC-2 | Stock and minimum stock ≥ 0. An archived product is read-only |
| LC-3 | Money is stored in integer minor units. Currencies are never mixed |
| LC-4 | Ticket transitions only as defined in the state machine. Closed is final |
| LC-5 | Translation keys: `[A-Za-z0-9_.-]`, ≤ 128 characters. Patterns use `{name}` placeholders |
| LC-6 | Language ∈ {en, de}. Unknown values in settings are rejected. Unknown values in requests fall back |

---

## Physical resource specifications

### P1 Resource types

| Resource | Type | Version |
| --- | --- | --- |
| D compiler | Software (build) | LDC 1.x / DMD 2.x |
| vibe.d | Software library | 0.10.7 |
| uim-foundation | Software library | 0.2.0 (`:i18n`, `:json`, `:yaml`, `:types`) |
| uim-framework | Software library | 26.12.3 (`:i18n`) |
| webview | Native library (static) | 0.12.0 |
| GTK / WebKitGTK | OS library | 3 / 4.1 |
| Tabler | CSS framework (embedded) | 1.0.0 |
| Diet (diet-ng) | Template engine (compile time) | 1.8.x |
| Desktop executable | Artifact | per example |

### P2 Resource structure

```
vibe-webview (library)
├── source/vibe/webview/*.d        implementation
├── source/vibe/desktop/*.d        public namespace (re-exports)
│   └── i18n.d                     → vibe.webview.i18n
├── native/linux/                  native build script, C++ shims
└── examples/
    ├── inventory-clean-architecture/   source/uim/inventory/{domain,application,ports,
    │                                   infrastructure,persistence,presentation}
    ├── service-desk/                   source/uim/servicedesk/…
    └── i18n-basics/
```

### P3 Resource connectivity

| From | To | Channel |
| --- | --- | --- |
| WebKit WebView | vibe.d listener | HTTP over `127.0.0.1:<port>` only |
| GUI thread | backend thread | `Mailbox` (bounded FIFO), `webview_dispatch` |
| Backend | filesystem | `data/*.json` (atomic write: temp file + rename) |
| Process | environment | `VIBE_DESKTOP_*`, `LANG`, `LC_*`, `INVENTORY_*` |

### P4 Resource functions

| Resource | Function |
| --- | --- |
| `libvibe_webview_native.a` | Window, navigation guard, clipboard |
| vibe.d | HTTP server, routing, Diet rendering |
| uim-foundation:i18n | Catalog storage, fallback chain, message formatting, plural rules, number/date formats |
| uim-framework:i18n | Parsing of `.properties`, `.po`, `.mo`, JSON catalogs |
| Tabler CSS | Visual design (embedded in the binary) |

### P5 Resource states

Native handle: *created → running → terminated → destroyed*. Destruction
happens only after the backend join. Repository files: *absent → written
(temp) → committed (renamed)*.

### P6 Resource sequence

See [uml.md §4](uml.md#4-sequence-startup-and-shutdown).

### P7 Data model

Physical storage of the filesystem repository (`data/inventory.json`):

```json
[
  { "id": "1", "sku": "BOLT-M8", "name": "Hex bolt M8 × 40", "priceCents": 35,
    "currency": "EUR", "quantity": 1200, "minimumStock": 200, "status": "active" }
]
```

Translation sources: `config/i18n/messages_{en,de}.properties` (inventory),
`config/i18n/{en,de}.json` (service desk), `assets/{en,de}.json` (i18n basics).
All are embedded at compile time.

### P8 Resource constraints

- Linux only for protected mode (needs `/dev/urandom` and the native navigation guard).
- No inline scripts or styles (CSP `script-src 'self'; style-src 'self'`). All assets are served from the binary.
- Tabler assets need npm only at first build (`prepare-tabler.sh`). Runtime needs no Node.js.
- One `DesktopApplication` per process. It is single-use.

---

## Architecture meta-data

### A1 Meta-data definitions

Diagrams use Mermaid. Identifiers: `CAP-n` capabilities, `N-n` logical nodes,
`LC-n` logical constraints.

### A2 Architecture products

| Product | Location |
| --- | --- |
| Overview, setup, configuration | [README.md](README.md) |
| UML diagrams | [uml.md](uml.md) |
| NAFv4 description | NAFv4.md (this document) |
| Localization guide | [docs/i18n.md](docs/i18n.md) |
| Feature guides | [docs/](docs/) |
| Reference implementation | [examples/inventory-clean-architecture](examples/inventory-clean-architecture/README.md) |

### A3 Architecture correspondence

| Capability | Service | Logical node | Physical resource / module |
| --- | --- | --- | --- |
| CAP-1 | Window | N2 | `WebView`, native archive |
| CAP-2 | Desktop hosting | N3 | `DesktopApplication`, vibe.d |
| CAP-3 | Request protection | N3 | `vibe.webview.security` |
| CAP-4 | Native bridge | N2/N3 | `bind*`, `Mailbox` |
| CAP-5 | Translation, negotiation | N3 | `vibe.desktop.i18n`, uim-foundation, uim-framework |
| CAP-6 | Resource, widgets | N2/N3 | `resources`, `widgets`, `chart*`, `graphics` |
| CAP-7 | Capture | N2/N3 | `signature`, `biometrics`, `document_signature` |
| CAP-8 | Business services | N4/N5 | `source/uim/<app>/…` layers |
| CAP-9 | Configuration | N6 | `DesktopSettings.withEnvironment`, `AppConfig` |

### A4 Methodology used

Clean / hexagonal architecture (ports and adapters), test-driven unit tests per
module, headless router tests for the HTTP adapters, and NAFv4 viewpoints for
documentation.

### A5 Architecture status

| Area | Status |
| --- | --- |
| Linux desktop hosting, protected mode | Implemented, CI-tested |
| English/German localization | Implemented, unit-tested |
| Clean hexagonal reference examples | Implemented, unit and headless HTTP tests |
| Windows/macOS | Not verified |
| Authenticated WebSocket upgrades, bounded shutdown | Open |

### A6 Architecture versions

| Version | Change |
| --- | --- |
| 0.3.0 | `DesktopApplication`, settings |
| 0.4.x | Protected mode, capabilities, widgets, graphics, documents, signatures |
| 0.5.0 | Localization (en/de) with uim-foundation/uim-framework, environment overrides, clean architecture examples, NAFv4/UML documentation |

### A7 Architecture compliance

| Rule | Check |
| --- | --- |
| Domain does not import vibe.d | Module imports in `source/uim/*/domain` |
| All UI texts exist in English and German | `coverage(DesktopLanguage.german).missing` is empty (unit tests, `--cli check-i18n`) |
| Protected mode on by default | `DesktopSettings` defaults and unit tests |
| No inline scripts | CSP header. Templates reference `/app.js` only |

### A8 Standards

| Standard | Use |
| --- | --- |
| NAFv4 | Architecture description |
| UML 2.5 (Mermaid notation) | Diagrams |
| RFC 9110 (HTTP semantics) | REST endpoints, `Accept-Language`, `Content-Language` |
| BCP 47 (restricted subset) | Language tags `en`, `de`, `de-CH`, … |
| CLDR plural rules | `one` / `other` categories |
| ISO 639-1 | Language codes |
| ISO 4217 | Currency code (`EUR`) |
| ISO 8601 | Timestamps in DTOs |
| W3C CSP Level 3 | Content Security Policy |
