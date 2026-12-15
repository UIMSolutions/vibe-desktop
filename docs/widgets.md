# Tabler widgets (initial API)

Import `vibe.webview.widgets` to compose static HTML fragments in D. The initial API includes text, button, badge, alert, card, stack, metric, progress, text input and table. Text and attribute values are escaped; no raw HTML or inline script API is exposed.

```d
auto page = widgetPage("Inventory", stack(
    metric("Products", "128"),
    card("Status", badge("Ready", Tone.success))
));
```

The example `examples/widget-gallery` uses the existing Tabler preparation script to embed CSS at build time and serves it using ResourceRegistry. Run on Linux with `dub run --compiler=ldc2` in that directory. Node/npm may be needed at build time but not at runtime. Protected mode remains enabled.

This is a rendering API, not yet a reactive widget framework. Buttons and inputs do not bind to D callbacks yet. Next steps: typed events via protected HTTP routes, form validation, layout grid, accessibility checks, state updates and advanced controls.
