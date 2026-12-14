module app;
import vibe.webview : WebView;
import vibe.webview.clipboard;
import std.json : JSONValue;

void main() {
    auto view = new WebView;
    scope(exit) view.close();
    view.title("Native clipboard");
    view.size(720, 480);
    auto clipboard = createNativeClipboard(DesktopCapabilities.grant(
        DesktopCapability.clipboardRead, DesktopCapability.clipboardWrite));
    view.bind("copyText", (JSONValue args) {
        auto values = args.array;
        if (values.length != 1) throw new Exception("One argument required");
        clipboard.writeText(values[0].str);
        return JSONValue(true);
    });
    view.bind("pasteText", (JSONValue args) => JSONValue(clipboard.readText()));
    view.html(`<!doctype html><meta charset="utf-8">
<style>body{font:18px system-ui;margin:36px}textarea{width:95%;height:100px}button{padding:10px;margin:6px}</style>
<h1>GTK clipboard</h1><p>Local trusted HTML only; native bindings enabled.</p>
<textarea id="value">Grüße aus D</textarea><br><button id="copy">Copy</button><button id="paste">Paste</button><p id="status"></p>
<script>const field=document.getElementById("value"),status=document.getElementById("status");
document.getElementById("copy").onclick=async()=>{try{await copyText(field.value);status.textContent="Copied"}catch(e){status.textContent=String(e)}};
document.getElementById("paste").onclick=async()=>{try{field.value=await pasteText();status.textContent="Pasted"}catch(e){status.textContent=String(e)}};
</script>`);
    view.run();
}
