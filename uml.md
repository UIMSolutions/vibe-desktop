# UML: vibe-desktop

Diagrams use [Mermaid](https://mermaid.js.org) and render on GitHub and in
most Markdown viewers. They describe the library (`vibe.desktop` /
`vibe.webview`) and the reference application
`examples/inventory-clean-architecture`.

1. [Component diagram: library](#1-component-diagram-library)
2. [Class diagram: application core](#2-class-diagram-application-core)
3. [Class diagram: localization](#3-class-diagram-localization)
4. [Sequence: startup and shutdown](#4-sequence-startup-and-shutdown)
5. [Sequence: protected request with language negotiation](#5-sequence-protected-request-with-language-negotiation)
6. [Sequence: asynchronous native binding](#6-sequence-asynchronous-native-binding)
7. [Component diagram: clean hexagonal application](#7-component-diagram-clean-hexagonal-application)
8. [Class diagram: inventory example](#8-class-diagram-inventory-example)
9. [State diagrams](#9-state-diagrams)
10. [Deployment diagram](#10-deployment-diagram)

## 1. Component diagram: library

```mermaid
flowchart LR
    subgraph App["Application (user code)"]
        Factory["RouterFactory<br/>URLRouter function()"]
        Main["main()"]
    end

    subgraph Lib["vibe-webview / vibe.desktop"]
        DA["DesktopApplication"]
        DS["DesktopSettings"]
        WV["WebView"]
        MB["Mailbox!AsyncRequest<br/>(queue)"]
        SEC["RequestPolicy + CSP<br/>(security)"]
        I18N["DesktopTranslations<br/>(i18n)"]
        RES["ResourceRegistry<br/>(resources)"]
        CAP["Capabilities / Clipboard /<br/>Dispatcher"]
        WID["Widgets / Charts /<br/>Graphics / Documents"]
    end

    subgraph Ext["External libraries"]
        VIBE["vibe.d 0.10.7<br/>HTTP server, router, Diet"]
        UIMF["uim-foundation:i18n<br/>catalogs, plurals, formatting"]
        UIMW["uim-framework:i18n<br/>.properties / .po / .mo loader"]
        NATIVE["libvibe_webview_native.a<br/>webview 0.12 + GTK/WebKitGTK"]
    end

    Main --> DS --> DA
    Main --> DA
    DA -->|calls on backend thread| Factory
    DA --> WV --> NATIVE
    DA --> MB
    DA --> SEC
    DA --> I18N
    Factory --> RES
    Factory --> WID
    DA --> VIBE
    I18N --> UIMF
    I18N --> UIMW
    CAP --> NATIVE
```

## 2. Class diagram: application core

```mermaid
classDiagram
    class DesktopSettings {
        +string title
        +int width
        +int height
        +ushort port
        +bool debugMode
        +bool protectedMode
        +uint backendQueueCapacity
        +uint backendBatchSize
        +uint backendPollIntervalMs
        +DesktopLanguage language
        +validate() void
        +withEnvironment() DesktopSettings
        +fromFile(path)$ DesktopSettings
        +fromJson(text)$ DesktopSettings
    }

    class DesktopApplication {
        -DesktopSettings options
        -RouterFactory factory
        -bool started
        +this(DesktopSettings, RouterFactory)
        +bind(name, handler) void
        +bindAsync(name, AsyncHandler) void
        +bindCancellableAsync(name, CancellableAsyncHandler) void
        +run(configure) void
    }

    class WebView {
        -Handle handle
        -Thread owner
        -bool managed
        -bool running
        +title(string) void
        +size(int, int) void
        +navigate(url) void
        +html(string) void
        +eval(js) void
        +bind(name, Handler) void
        +bindAsync(name, AsyncHandler) void
        +run() void
        +terminate() void
        +close() void
    }

    class BackendCancellationToken {
        -shared bool requested
        +isCancellationRequested() bool
    }

    class Mailbox~T~ {
        +push(T) bool
        +drain(size_t) T[]
        +close() void
    }

    class RequestPolicy {
        +string authority
        +string token
        +origin() string
        +validate(host, origin, method, token, upgrade, path) int
    }

    DesktopApplication --> DesktopSettings
    DesktopApplication --> WebView : owns
    DesktopApplication ..> RequestPolicy : protected mode
    DesktopApplication ..> BackendCancellationToken : creates
    WebView --> Mailbox~T~ : async requests
    DesktopSettings --> DesktopLanguage
```

## 3. Class diagram: localization

```mermaid
classDiagram
    class DesktopLanguage {
        <<enumeration>>
        english = "en"
        german = "de"
    }

    class DesktopTranslations {
        -TranslationCatalog[DesktopLanguage] layers
        -TranslationService service
        -DesktopLanguage fallbackLanguage
        +add(language, entries) DesktopTranslations
        +addJson(language, json) DesktopTranslations
        +importFile(language, fileName, content) size_t
        +importPath(language, path) size_t
        +translate(key, language, parameters) string
        +plural(key, language, count, parameters) string
        +number(value, language) string
        +date(Date, language) string
        +coverage(language) CatalogDifference
        +catalogJson(language) JSONValue
    }

    class TranslationService {
        <<uim-foundation>>
        +register(TranslationCatalog) bool
        +translate(key, Locale, parameters) string
        +translatePlural(key, Locale, count, parameters) string
    }

    class TranslationCatalog {
        <<uim-foundation>>
        +locale() Locale
        +tryGet(key, value) bool
        +keys() string[]
    }

    class I18nCatalog {
        <<uim-framework>>
        +messages() I18nMessage[]
    }

    class LanguageFunctions {
        <<module functions>>
        +parseDesktopLanguage(string) DesktopLanguage
        +tryParseDesktopLanguage(string, out DesktopLanguage) bool
        +negotiateLanguage(acceptLanguage, fallback) DesktopLanguage
        +languageFromEnvironment(fallback) DesktopLanguage
        +requestLanguage(query, header, acceptLanguage, fallback) DesktopLanguage
    }

    DesktopTranslations --> TranslationService : rebuilt after each change
    DesktopTranslations --> TranslationCatalog : one merged layer per language
    DesktopTranslations ..> I18nCatalog : importFile() via loadCatalog()
    DesktopTranslations --> DesktopLanguage
    LanguageFunctions ..> DesktopLanguage
```

Lookup order for `translate(key, de)`: German catalog (built-ins merged with
application layers; later layers win) → fallback catalog (English) → the key
itself.

## 4. Sequence: startup and shutdown

```mermaid
sequenceDiagram
    autonumber
    participant M as main thread (GUI)
    participant DA as DesktopApplication
    participant W as WebView (native)
    participant B as backend thread
    participant R as RouterFactory

    M->>DA: run()
    DA->>DA: options.validate(), newSessionToken()
    DA->>W: webview_create()
    DA->>W: restrict_navigation(port) (protected)
    DA->>B: start thread
    B->>R: factory()
    R-->>B: URLRouter
    B->>B: listenHTTP(127.0.0.1:port), setTimer(poll)
    B-->>DA: ready.notify()
    DA->>W: title(), size(), navigate(origin/#token)
    DA->>W: runLoop()
    Note over W: user closes the window
    W-->>DA: loop returns
    DA->>B: cancellation.requestCancellation(), mailbox.close()
    B->>B: exitEventLoop(), stopListening()
    DA->>B: join()
    DA->>W: webview_destroy()
```

## 5. Sequence: protected request with language negotiation

```mermaid
sequenceDiagram
    autonumber
    participant JS as app.js (WebView)
    participant P as protected listener
    participant RP as RequestPolicy
    participant API as InventoryApi (presentation/http)
    participant UC as InventoryInteractor
    participant L as LocalizationService

    JS->>P: POST /api/products<br/>X-Desktop-Token, X-Desktop-Language: de
    P->>P: set CSP, no-store, nosniff headers
    P->>RP: validate(host, origin, method, token, upgrade, path)
    alt rejected
        RP-->>P: 401/403/405
        P-->>JS: "Anfrage abgelehnt" (settings.language)
    else accepted
        RP-->>P: 200
        P->>API: router.handleRequest
        API->>API: requestLanguage(?lang, header, Accept-Language)
        API->>UC: createProduct(dto)
        alt business rule violated
            UC-->>API: DomainException(key, params)
            API->>L: error(e, de)
            API-->>JS: 422 {"error": "Die Artikelnummer … existiert bereits."}
        else ok
            UC-->>API: ProductView
            API->>L: money(), number(), t("stock.low")
            API-->>JS: 201 {… "priceText": "1.234,50 €"}
        end
    end
```

## 6. Sequence: asynchronous native binding

Compatibility mode only. Native bindings are disabled in protected mode.

```mermaid
sequenceDiagram
    participant JS as JavaScript
    participant G as GUI thread (bridge)
    participant Q as Mailbox
    participant B as backend timer
    participant H as AsyncHandler

    JS->>G: window.work(args) → Promise
    G->>Q: push(AsyncRequest)
    alt queue full or closed
        G-->>JS: reject "Backend queue unavailable"
    end
    loop every backendPollIntervalMs
        B->>Q: drain(backendBatchSize)
        B->>H: handler(args[, token])
        H-->>B: JSONValue
        B-->>JS: webview_return(id, 0, result)
    end
```

## 7. Component diagram: clean hexagonal application

```mermaid
flowchart TB
    subgraph Presentation["presentation (driving adapters)"]
        WEB["web<br/>InventoryPages (Diet + Tabler)"]
        HTTP["http<br/>InventoryApi (REST/JSON)"]
        CLI["cli<br/>runCli()"]
    end

    subgraph Core["hexagon"]
        subgraph Ports["ports"]
            PUC["usecases<br/>InventoryUseCases"]
            PREPO["repositories<br/>ProductRepository"]
        end
        subgraph Application["application"]
            INT["usecases<br/>InventoryInteractor"]
            DTO["dtos<br/>CreateProductRequest, ProductView, InventorySummary"]
            L10N["services<br/>LocalizationService"]
        end
        subgraph Domain["domain"]
            ENT["entities<br/>Product"]
            TYP["types<br/>Sku, Money"]
            ENUM["enumerations<br/>ProductStatus, StockLevel"]
            SVC["services<br/>StockValuation"]
            EXC["exceptions<br/>DomainException, NotFoundException"]
        end
    end

    subgraph Persistence["persistence (driven adapters)"]
        MEM["repositories<br/>MemoryProductRepository"]
        FILE["repositories<br/>FileProductRepository"]
        MAP["mappers<br/>ProductMapper"]
        REC["records<br/>ProductRecord"]
    end

    subgraph Infrastructure["infrastructure"]
        CFG["configuration<br/>AppConfig"]
        LOG["logging<br/>AppLogger"]
        MON["monitoring<br/>RequestMetrics"]
    end

    WEB --> L10N
    HTTP --> PUC
    HTTP --> L10N
    CLI --> PUC
    PUC -.implemented by.-> INT
    INT --> PREPO
    INT --> Domain
    PREPO -.implemented by.-> MEM
    MEM --> MAP --> REC
    FILE --> MEM
    MAP --> ENT
    HTTP --> MON
    L10N -->|vibe.desktop.i18n| I18N[("DesktopTranslations")]
```

Dependencies point inward: presentation → ports → application → domain.
Persistence implements the driven ports. `source/app.d` (the composition root)
is the only place where adapters and core are wired together.

## 8. Class diagram: inventory example

```mermaid
classDiagram
    class Product {
        +immutable string id
        +immutable Sku sku
        -string name_
        -Money price_
        -long quantity_
        -long minimumStock_
        -ProductStatus status_
        +rename(string) void
        +adjustStock(long delta) void
        +archive() void
        +isArchived() bool
    }
    class Sku { +toString() string }
    class Money {
        +long cents
        +string currency
        +times(long) Money
        +plus(Money) Money
    }
    class StockValuation {
        <<domain service>>
        +level(Product)$ StockLevel
        +value(Product)$ Money
        +total(Product[])$ Money
    }
    class DomainException {
        +string messageKey
        +string[string] parameters
    }
    class InventoryUseCases {
        <<interface>>
        +listProducts(includeArchived) ProductView[]
        +getProduct(id) ProductView
        +createProduct(CreateProductRequest) ProductView
        +adjustStock(id, delta) ProductView
        +archiveProduct(id) ProductView
        +summary() InventorySummary
    }
    class ProductRepository {
        <<interface>>
        +all() Product[]
        +find(id) Product
        +existsSku(sku) bool
        +save(Product) void
        +nextId() string
    }
    class InventoryInteractor
    class MemoryProductRepository
    class FileProductRepository

    Product *-- Sku
    Product *-- Money
    Product --> ProductStatus
    StockValuation ..> Product
    InventoryInteractor ..|> InventoryUseCases
    InventoryInteractor --> ProductRepository
    MemoryProductRepository ..|> ProductRepository
    FileProductRepository --|> MemoryProductRepository
    NotFoundException --|> DomainException
```

## 9. State diagrams

### Product lifecycle (inventory)

```mermaid
stateDiagram-v2
    [*] --> Active : createProduct
    Active --> Active : adjustStock(delta)<br/>[quantity + delta ≥ 0]
    Active --> Archived : archive
    Archived --> [*]
    note right of Archived : read-only, changes raise<br/>error.product.archived
```

### Ticket lifecycle (service desk)

```mermaid
stateDiagram-v2
    [*] --> open : open(subject, priority)
    open --> inProgress : start(assignee)
    inProgress --> resolved : resolve(resolution)
    inProgress --> open : reopen
    resolved --> open : reopen
    resolved --> closed : close
    closed --> [*]
```

### Desktop application runtime

```mermaid
stateDiagram-v2
    [*] --> Configured : new DesktopApplication(settings, factory)
    Configured --> Starting : run()
    Starting --> Failed : backend startup error
    Starting --> Running : ready + navigate
    Running --> Stopping : window closed / terminate()
    Running --> Stopping : backend loop failure
    Stopping --> [*] : cancellation, join, destroy
    Failed --> [*] : exception
```

## 10. Deployment diagram

```mermaid
flowchart LR
    subgraph Host["Workstation (Linux, GTK3, WebKitGTK 4.1)"]
        subgraph Proc["desktop executable (single process)"]
            GUI["GUI thread<br/>WebKit WebView"]
            BE["backend thread<br/>vibe.d HTTP 127.0.0.1:port"]
            RES[("embedded resources<br/>Tabler CSS, JS, Diet output,<br/>i18n catalogs")]
        end
        DATA[("data/*.json<br/>optional filesystem storage")]
        ENV["environment<br/>VIBE_DESKTOP_*, LANG"]
    end
    GUI -- "HTTP loopback + session token" --> BE
    BE --- RES
    BE --- DATA
    ENV -.-> Proc
```
