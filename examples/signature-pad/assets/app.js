(() => {
  "use strict";
  history.replaceState(null, "", "/");
  const $ = id => document.getElementById(id);
  const pad = new VibeSignaturePad($("pad"), () => {
    $("data").value = "";
    $("export").disabled = !pad.ready;
    $("status").textContent = pad.ready ? "Mark captured locally." : "No completed mark.";
  });
  $("undo").onclick = () => pad.undo();
  $("clear").onclick = () => pad.clear();
  $("export").onclick = () => {
    try { $("data").value = pad.toJson(); }
    catch (e) { $("status").textContent = e.message; }
  };
})();
