"use strict";
const token = location.hash.slice(1);
history.replaceState(null, "", "/");
const headers = { "X-Desktop-Token": token };
const $ = (id) => document.getElementById(id);

async function getJson(url) {
  const r = await fetch(url, { headers });
  if (!r.ok) throw new Error(r.status + " " + r.statusText);
  return r.json();
}

// Apply static texts from the catalog of the selected language.
async function applyCatalog(lang) {
  const catalog = await getJson("/api/catalog/" + lang);
  document.documentElement.lang = lang;
  for (const el of document.querySelectorAll("[data-i18n]")) {
    el.textContent = catalog[el.dataset.i18n] ?? el.dataset.i18n;
  }
  document.title = catalog["demo.title"];
}

async function refresh() {
  const lang = $("language").value;
  const q = new URLSearchParams({ lang, name: $("name").value, count: $("count").value || "0" });
  const data = await getJson("/api/demo?" + q);
  for (const key of ["greeting", "files", "number", "date", "negotiated", "coverage"]) $(key).textContent = data[key];
}

function run(task) { task().then(() => ($("error").textContent = "")).catch((e) => ($("error").textContent = e.message)); }

$("language").addEventListener("change", () => run(async () => { await applyCatalog($("language").value); await refresh(); }));
$("name").addEventListener("input", () => run(refresh));
$("count").addEventListener("input", () => run(refresh));

run(async () => {
  const start = await getJson("/api/demo");
  $("language").value = start.language;
  await applyCatalog(start.language);
  await refresh();
});
