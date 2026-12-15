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

## Responsive layouts and input controls

```d
card("Product", grid(2,
    column(textInput("Name", "name"), numberInput("Quantity", "quantity", 1, true)),
    column(dateInput("Delivery", "delivery"), checkbox("Active", "active", true))
), textArea("Notes", "notes"));
```

`grid` accepts one to six columns from the medium breakpoint, stacking on narrow screens. `row` wraps and `column` is a vertical stack. Additional controls include radioButton and selectInput (with SelectOption values). Number fields accept integer initial values; date fields validate ISO dates. Required flags are browser constraints only; server-side validation and submission/data binding are not yet provided. The gallery demonstrates rendering and local input interactions, not persistence.

## Scoped form submission

Wrap named controls and an eventButton in formFields. The event adapter validates browser constraints and sends a JSON object via the existing protected POST endpoint. Checkbox values are booleans; other controls transmit strings; unchecked radios and disabled fields are omitted. Duplicate names are rejected except unchecked radios. FieldValues decodes strings, integers and booleans, rejects missing fields and supports an explicit allowlist. Applications must independently validate all business constraints and request sizes before reading bodies. The gallery demonstrates an in-memory ProductDraft, not persistent storage. This is one-way submission, not automatic two-way binding.
