module app;
import vibe.webview : WebView;
import std.json : JSONValue, JSONType;

void main() {
    auto view = new WebView;
    scope(exit) view.close();
    view.title("Standalone calculator");
    view.size(640, 480);
    view.bind("addNumbers", (JSONValue args) {
        auto values = args.array;
        if (values.length != 2) throw new Exception("Two numbers required");
        double number(JSONValue value) {
            switch (value.type) {
                case JSONType.integer: return cast(double) value.integer;
                case JSONType.uinteger: return cast(double) value.uinteger;
                case JSONType.float_: return value.floating;
                default: throw new Exception("Number required");
            }
        }
        return JSONValue(number(values[0]) + number(values[1]));
    });
    view.html(`<!doctype html><meta charset="utf-8">
<style>body{font:18px system-ui;margin:36px}input,button{padding:10px;margin:6px;max-width:140px}</style>
<h1>Standalone calculator</h1><p>No HTTP server required.</p>
<input id="a" type="number" value="10"><input id="b" type="number" value="20">
<button id="sum">Add</button><p id="result"></p>
<script>document.getElementById("sum").onclick=async()=>{
const a=document.getElementById("a").valueAsNumber,b=document.getElementById("b").valueAsNumber;
const out=document.getElementById("result");
try{if(!Number.isFinite(a)||!Number.isFinite(b))throw Error("Enter two numbers");out.textContent=await addNumbers(a,b)}
catch(e){out.textContent=String(e)}
};</script>`);
    view.run();
}
