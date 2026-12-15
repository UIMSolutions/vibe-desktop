# Tabler widgets (initial API)

Import `vibe.webview.widgets` to compose static HTML fragments in D. The initial API includes text, button, badge, alert, card, stack, metric, progress, text input and table. Text and attribute values are escaped; no raw HTML or inline script API is exposed.

```d
auto page = widgetPage("Inventory", stack(
    metric("Products", "128"),
    card("Status", badge("Ready", Tone.success))
));
```

The example `examples/widget-gallery` uses the existing Tabler preparation script to embed CSS at build time and serves it using ResourceRegistry. Run on Linux with `dub run --compiler=ldc2` in that directory. Node/npm may be needed at build time but not at runtime. Protected mode remains enabled.

The opt-in event adapter supports action buttons and one status element per page. Use `widgetPage(title, body, true)`, register `widgetEventScript` as `/app.js`, and register an explicit POST handler at `/api/widgets/action/<action>`. The adapter reads the existing session token from the URL fragment, removes the fragment, and sends the token in the protected request header. Responses are rendered as text, not HTML. The gallery demonstrates a save action without persistence. Input binding, general reactive state, multiple status targets, form validation and browser-level event tests remain future work.
