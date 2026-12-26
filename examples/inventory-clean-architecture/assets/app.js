// Inventory frontend. The protected-mode token is read from the URL fragment
// once and kept in memory only. All data comes from the localized REST API.
"use strict";
const token = location.hash.slice(1);
history.replaceState(null, "", location.pathname + location.search);
const lang = document.documentElement.lang || "en";
const headers = { "X-Desktop-Token": token, "X-Desktop-Language": lang };
let messages = {};

// Named {parameter} substitution, same syntax as uim-foundation formatMessage.
function t(key, params = {}) {
  const pattern = messages[key] ?? key;
  return pattern.replace(/\{(\w+)\}/g, (m, name) => (name in params ? String(params[name]) : m));
}

function status(text, kind = "success") {
  const box = document.getElementById("status");
  box.className = "alert alert-" + kind;
  box.textContent = text;
}

async function api(path, options = {}) {
  const response = await fetch(path, {
    ...options,
    headers: { ...headers, ...(options.body ? { "Content-Type": "application/json" } : {}) },
  });
  if (response.status === 401) throw new Error(t("message.session"));
  const data = await response.json().catch(() => ({}));
  if (!response.ok) throw new Error(data.error || t("error.request.invalid"));
  return data;
}

function cell(text, className) {
  const td = document.createElement("td");
  td.textContent = text;
  if (className) td.className = className;
  return td;
}

function button(label, className, action) {
  const b = document.createElement("button");
  b.type = "button";
  b.className = "btn btn-sm " + className;
  b.textContent = label;
  b.onclick = () => action().then(refresh).catch((e) => status(e.message, "danger"));
  return b;
}

async function refresh() {
  const archived = document.getElementById("show-archived").checked ? "?archived=1" : "";
  const [summary, products] = await Promise.all([api("/api/summary"), api("/api/products" + archived)]);
  document.getElementById("summary-active").textContent = summary.activeText;
  document.getElementById("summary-value").textContent = summary.totalValueText;
  document.getElementById("summary-low").textContent = summary.lowStockText;
  const body = document.getElementById("products");
  body.replaceChildren();
  for (const p of products) {
    const row = document.createElement("tr");
    const badge = document.createElement("span");
    badge.className = "badge badge-" + p.stockLevel;
    badge.textContent = p.status === "archived" ? p.statusText : p.stockLevelText;
    const level = document.createElement("td");
    level.append(badge);
    const actions = document.createElement("td");
    if (p.status !== "archived") {
      const stock = (delta) => () => api(`/api/products/${p.id}/stock`, { method: "POST", body: JSON.stringify({ delta }) });
      actions.append(
        button(t("action.receive"), "btn-outline-success", stock(1)),
        button(t("action.issue"), "btn-outline-warning", stock(-1)),
        button(t("action.archive"), "btn-outline-secondary", () => api(`/api/products/${p.id}/archive`, { method: "POST" })),
      );
    }
    row.append(cell(p.sku), cell(p.name), cell(p.priceText, "text-end"), cell(p.quantityText, "text-end"),
      cell(p.valueText, "text-end"), level, actions);
    body.append(row);
  }
}

document.getElementById("create").addEventListener("submit", async (event) => {
  event.preventDefault();
  const form = new FormData(event.target);
  try {
    const product = await api("/api/products", {
      method: "POST",
      body: JSON.stringify({
        sku: form.get("sku"),
        name: form.get("name"),
        priceCents: Number.parseInt(form.get("priceCents"), 10),
        quantity: Number.parseInt(form.get("quantity"), 10),
        minimumStock: Number.parseInt(form.get("minimumStock"), 10),
      }),
    });
    status(t("message.created", { sku: product.sku }));
    event.target.reset();
    await refresh();
  } catch (e) {
    status(e.message, "danger");
  }
});

document.getElementById("show-archived").addEventListener("change", () => refresh().catch((e) => status(e.message, "danger")));

// Switching language re-renders the server-side page; the token travels in the fragment again.
for (const b of document.querySelectorAll(".lang-switch")) {
  b.addEventListener("click", () => location.replace("/?lang=" + b.dataset.lang + "#" + token));
}

api("/api/i18n")
  .then((catalog) => { messages = catalog; return refresh(); })
  .catch((e) => status(e.message, "danger"));
