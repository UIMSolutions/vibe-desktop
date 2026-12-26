# Inventory: clean hexagonal reference application (EN/DE)

A bilingual desktop inventory application that follows the vibe-desktop clean
hexagonal layout. It shows how to structure a real application around
`DesktopApplication`, Tabler, Diet templates and the `vibe.desktop.i18n` module.

```
config/default.json                 defaults (desktop settings, storage)
config/i18n/messages_{en,de}.properties   texts, parsed by uim-framework
views/layout.dt, views/index.dt     Diet templates (Tabler), rendered per language
assets/app.js, assets/app.css       frontend logic and style additions
data/                               filesystem repository (INVENTORY_STORAGE=filesystem)
source/app.d                        composition root
source/uim/inventory/
  domain/        entities (Product), types (Sku, Money), enumerations,
                 services (StockValuation), exceptions (DomainException)
  ports/         usecases (InventoryUseCases), repositories (ProductRepository)
  application/   usecases (InventoryInteractor), dtos, services (LocalizationService)
  infrastructure/ configuration (AppConfig), logging, monitoring (RequestMetrics)
  persistence/   repositories (memory, filesystem), mappers, records
  presentation/  http (REST), web (Diet pages), cli
  tests/         headless router tests (no window, no socket)
```

## Run

    dub run --compiler=ldc2                         # desktop window
    dub test --compiler=ldc2                        # unit + headless HTTP tests
    ./inventory --cli list --lang de                # CLI adapter
    ./inventory --cli summary
    ./inventory --cli check-i18n                    # German catalog complete?

The first build needs npm to fetch the Tabler CSS (`../prepare-tabler.sh`). The
CSS is embedded in the executable afterwards.

## Configuration

Precedence: embedded `config/default.json` → file named in `INVENTORY_CONFIG` → environment.

| Variable | Meaning |
| --- | --- |
| `VIBE_DESKTOP_LANGUAGE` (or `LANG`) | `en` / `de` start language |
| `VIBE_DESKTOP_PORT`, `VIBE_DESKTOP_TITLE` | Desktop settings |
| `INVENTORY_STORAGE` | `memory` (default) or `filesystem` |
| `INVENTORY_DATA_PATH` | JSON file for filesystem storage (default `data/inventory.json`) |
| `INVENTORY_SEED` | `true`/`false`: insert demo products into an empty store |

## Languages

- The page shell is rendered on the server in the negotiated language
  (`?lang=`, then `Accept-Language`, then settings). The EN/DE buttons reload the page with
  `?lang=` and keep the protected-mode token in the URL fragment.
- API calls send `X-Desktop-Language`. Responses contain formatted values
  (`priceText`: `€1,234.50` / `1.234,50 €`) and translated status texts.
- Domain errors are thrown as keys (`error.sku.duplicate`) and translated in
  the presentation layer.

## REST API (token-protected)

| Method | Path | Body |
| --- | --- | --- |
| GET | `/api/products[?archived=1]` | |
| GET | `/api/products/:id` | |
| POST | `/api/products` | `{"sku","name","priceCents","quantity","minimumStock"}` |
| POST | `/api/products/:id/stock` | `{"delta": ±n}` |
| POST | `/api/products/:id/archive` | |
| GET | `/api/summary` | |
| GET | `/api/i18n` | frontend catalog |
| GET | `/api/metrics` | request counters, recent events |

Status codes: 201 created, 404 unknown product, 422 business rule violated,
400 malformed request. Error bodies are `{"error": "<localized text>"}`.
