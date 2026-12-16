(() => {
  const token = location.hash.slice(1);
  history.replaceState(null, "", "/");
  const status = document.getElementById("status");
  let chart, config, kind = "bar";
  function render() {
    if (chart) { chart.destroy(); chart = undefined; }
    chart = new Chart(document.getElementById("chart"), {...config, type: kind});
  }
  async function refresh() {
    const button = document.getElementById("refresh");
    button.disabled = true;
    try {
      const response = await fetch("/api/chart", {headers: {"X-Desktop-Token": token}});
      if (!response.ok) throw new Error("Request rejected");
      config = await response.json();
      render();
      status.textContent = "Chart loaded";
    } catch (error) { status.textContent = String(error); }
    finally { button.disabled = false; }
  }
  document.getElementById("refresh").addEventListener("click", refresh);
  document.getElementById("toggle").addEventListener("click", () => {
    kind = kind === "bar" ? "line" : "bar";
    if (config) render();
  });
  refresh();
})();
