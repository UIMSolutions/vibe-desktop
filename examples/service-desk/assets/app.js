"use strict";
const token = location.hash.slice(1);
history.replaceState(null, "", "/");
let lang = "en";
let catalog = {};
let filter = "";
const $ = (id) => document.getElementById(id);
const t = (key, p = {}) => (catalog[key] ?? key).replace(/\{(\w+)\}/g, (m, n) => (n in p ? String(p[n]) : m));

async function api(path, body) {
  const r = await fetch(path, {
    method: body ? "POST" : "GET",
    headers: { "X-Desktop-Token": token, "X-Desktop-Language": lang, ...(body ? { "Content-Type": "application/json" } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await r.json().catch(() => ({}));
  if (!r.ok) throw new Error(data.error || r.statusText);
  return data;
}

function message(text, error = false) { $("message").textContent = text; $("message").className = error ? "error" : ""; }

async function setLanguage(code) {
  const config = await api("/api/config?lang=" + code);
  lang = config.language;
  catalog = config.catalog;
  document.documentElement.lang = lang;
  document.title = t("app.title");
  for (const el of document.querySelectorAll("[data-i18n]")) el.textContent = t(el.dataset.i18n);
  for (const b of document.querySelectorAll("#languages button")) b.classList.toggle("active", b.dataset.lang === lang);
  await load();
}

function badge(text, cls = "") { const s = document.createElement("span"); s.className = "badge " + cls; s.textContent = text; return s; }

async function act(ticket, action) {
  const body = {};
  if (action === "start") { body.assignee = prompt(t("app.prompt.assignee")) ?? ""; }
  if (action === "resolve") { body.resolution = prompt(t("app.prompt.resolution")) ?? ""; }
  await api(`/api/tickets/${ticket.number}/${action}`, body);
  await load();
}

async function load() {
  const tickets = await api("/api/tickets" + (filter ? "?status=" + filter : ""));
  const list = $("tickets");
  list.replaceChildren();
  if (!tickets.length) { const li = document.createElement("li"); li.textContent = t("app.empty"); list.append(li); }
  for (const ticket of tickets) {
    const li = document.createElement("li");
    const h = document.createElement("h3");
    h.textContent = `#${ticket.number} ${ticket.subject}`;
    const meta = document.createElement("div");
    meta.className = "meta";
    meta.append(badge(ticket.statusText), badge(ticket.priorityText, ticket.priority));
    if (ticket.overdue) meta.append(badge(t("app.overdue"), "overdue"));
    meta.append(`${t("app.created")}: ${ticket.createdText} · ${t("app.due")}: ${ticket.dueText}` +
      (ticket.assignee ? ` · ${t("app.assignee")}: ${ticket.assignee}` : ""));
    const actions = document.createElement("div");
    actions.className = "actions";
    for (const a of ticket.actions) {
      const b = document.createElement("button");
      b.type = "button";
      b.textContent = a.label;
      b.onclick = () => act(ticket, a.id).catch((e) => message(e.message, true));
      actions.append(b);
    }
    li.append(h, meta, actions);
    list.append(li);
  }
}

$("create").addEventListener("submit", async (event) => {
  event.preventDefault();
  const form = new FormData(event.target);
  try {
    const ticket = await api("/api/tickets", { subject: form.get("subject"), priority: form.get("priority") });
    message(`#${ticket.number} ${ticket.statusText}`);
    event.target.reset();
    await load();
  } catch (e) { message(e.message, true); }
});
for (const b of document.querySelectorAll("#languages button")) b.onclick = () => setLanguage(b.dataset.lang).catch((e) => message(e.message, true));
for (const b of document.querySelectorAll("#filters button")) {
  b.onclick = () => {
    filter = b.dataset.status;
    for (const x of document.querySelectorAll("#filters button")) x.classList.toggle("active", x === b);
    load().catch((e) => message(e.message, true));
  };
}
// Start with the language chosen by the backend (settings / environment / Accept-Language).
api("/api/config").then((c) => setLanguage(c.language)).catch((e) => message(e.message, true));
