module app;
import vibe.desktop;
import vibe.desktop.widgets;
import vibe.desktop.resources;
import vibe.http.router : URLRouter;
import vibe.vibe;

struct ProductDraft {
    string name;
    long quantity;
    bool active;
}

URLRouter createRouter() {
    ProductDraft draft;
    auto resources = new ResourceRegistry;
    resources.addText("/style.css", import("tabler.min.css"));
    resources.addText("/app.js", widgetEventScript);
    resources.addText("/", widgetPage("Widget gallery", stack(
        grid(3, metric("Products", "128"), metric("Orders", "24"), metric("Transports", "7")),
        card("Controls", eventButton("Save", "save"), eventStatus("Ready"), button("Unavailable", Tone.secondary, true),
            badge("Active", Tone.success), textInput("Name", "name")),
        card("Product form", formFields(grid(2,
            column(textInput("Name", "product"), numberInput("Quantity", "quantity", 1, true), dateInput("Delivery", "delivery")),
            column(selectInput("Category", "category", [SelectOption("hardware", "Hardware"), SelectOption("software", "Software")], "hardware"),
                checkbox("Active", "active", true), row(radioButton("Internal", "kind", "internal", true), radioButton("External", "kind", "external")))),
            textArea("Notes", "notes"), formErrors(), eventButton("Validate product", "product"))),
        card("Status", alert("All systems ready", Tone.success), progress(75, "Completion")),
        card("Inventory", table(["Product", "Status"], [["Server", "Ready"], ["Client", "Pending"]]))
    ), true), "text/html; charset=utf-8");
    auto router = new URLRouter;
    mountResources(router, resources);
    router.post("/api/widgets/action/save", (req, res) {
        res.writeBody("Save action received", "text/plain");
    });
    router.post("/api/widgets/action/product", (HTTPServerRequest req, HTTPServerResponse res) {
        try {
            auto fields = FieldValues(req.bodyReader.readAllUTF8());
            fields.requireOnly(["product", "quantity", "delivery", "category", "active", "kind", "notes"]);
            auto name = fields.text("product");
            auto quantity = fields.integer("quantity");
            WidgetValidation result;
            if (!name.length || name.length > 200)
                result.reject("product", "Name must contain 1 to 200 characters");
            if (quantity < 1 || quantity > 1000000)
                result.reject("quantity", "Quantity must be between 1 and 1000000");
            if (result.valid()) {
                draft = ProductDraft(name, quantity, fields.boolean("active"));
                result.message = "Product draft validated: " ~ draft.name;
            } else {
                res.statusCode = 400;
                result.message = "Check product fields";
            }
            res.writeBody(result.toJson(), "application/json");
        } catch (Exception) {
            res.statusCode = 400;
            res.writeBody("Invalid product data", "text/plain");
        }
    });
    return router;
}

void main() {
    DesktopSettings settings;
    settings.title = "Tabler widget gallery";
    settings.port = 18791;
    (new DesktopApplication(settings, &createRouter)).run();
}
