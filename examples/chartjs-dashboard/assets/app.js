(() => {
  const token = location.hash.slice(1);
  history.replaceState(null, "", "/");
  const status = document.getElementById("status");
  const button = document.getElementById("refresh");
  const charts = new Map();
  let timer, busy = false, dark = false, model = [];
  function render(items) {
    for (const chart of charts.values()) chart.destroy();
    charts.clear();
    Chart.defaults.color = dark ? "#e5e7eb" : "#374151";
    for (const item of items) {
      const canvas = document.getElementById("chart-" + item.id);
      if (!canvas) throw new Error("Missing chart canvas");
      const config = structuredClone(item.config);
      if (item.sparkline) {
        config.options = {...config.options, plugins: {...config.options?.plugins, legend: {display: false}},
          scales: {x: {display: false}, y: {display: false}}, elements: {point: {radius: 0}}};
      }
      charts.set(item.id, new Chart(canvas, config));
    }
  }
  async function refresh() {
    if (busy) return;
    busy = true;
    button.disabled = true;
    try {
      const response = await fetch("/api/dashboard", {headers: {"X-Desktop-Token": token}});
      if (!response.ok) throw new Error("Request rejected");
      model = await response.json();
      render(model);
      status.textContent = "Charts loaded";
    } catch (error) { status.textContent = String(error); }
    finally { busy = false; button.disabled = false; }
  }
  button.addEventListener("click", refresh);
  document.getElementById("csv").addEventListener("click", async event => {
    const control = event.currentTarget;
    control.disabled = true;
    try {
      const response = await fetch("/api/chart.csv", {headers: {"X-Desktop-Token": token}});
      if (!response.ok) throw new Error("CSV request rejected");
      document.getElementById("csv-data").value = await response.text();
      document.getElementById("csv-panel").hidden = false;
      status.textContent = "CSV ready to copy";
    } catch (error) { status.textContent = String(error); }
    finally { control.disabled = false; }
  });
  document.getElementById("theme").addEventListener("click", () => {
    dark = !dark;
    document.documentElement.setAttribute("data-bs-theme", dark ? "dark" : "light");
    render(model);
  });
  document.getElementById("live").addEventListener("change", event => {
    clearInterval(timer);
    if (event.target.checked) timer = setInterval(refresh, 10000);
  });
  window.addEventListener("pagehide", () => {
    clearInterval(timer);
    for (const chart of charts.values()) chart.destroy();
    charts.clear();
  });
  refresh();
})();
