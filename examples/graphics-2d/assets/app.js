"use strict";
const token = location.hash.slice(1);
history.replaceState(null, "", location.pathname);
function contextAvailable(kind) {
    try {
        const canvas = document.createElement("canvas");
        const ctx = canvas.getContext(kind);
        if (!ctx) return false;
        if (kind.startsWith("webgl")) {
            const ext = ctx.getExtension("WEBGL_lose_context");
            if (ext) ext.loseContext();
        }
        return true;
    } catch (_) { return false; }
}
const capabilities = {
    svg: typeof SVGSVGElement !== "undefined",
    canvas2d: contextAvailable("2d"),
    webgl1: contextAvailable("webgl"),
    webgl2: contextAvailable("webgl2"),
    webgpu: !!navigator.gpu
};
document.querySelector("#capabilities").textContent = JSON.stringify(capabilities, null, 2);
fetch("/api/graphics", {
    method: "POST",
    headers: {"X-Desktop-Token": token},
    body: new URLSearchParams({capabilities: JSON.stringify(capabilities)})
}).then(r => { if (!r.ok) throw Error("HTTP " + r.status); return r.text(); })
  .then(t => document.querySelector("#backend").textContent = "Backend preference: " + t)
  .catch(e => document.querySelector("#backend").textContent = String(e));

const canvas = document.querySelector("#scene");
const ctx = canvas.getContext("2d");
const status = document.querySelector("#status");
if (!ctx) {
    status.textContent = "Canvas 2D unavailable";
} else {
    let zoom = 1, offset = {x: 0, y: 0}, drag = null;
    const boxes = Array.from({length: 12}, (_, i) => ({
        x: 90 + (i % 4) * 195, y: 90 + Math.floor(i / 4) * 125,
        w: 140, h: 75, id: "Storage " + (i + 1), occupied: i % 3 !== 0
    }));
    let selected = null;
    function draw() {
        ctx.setTransform(1,0,0,1,0,0);
        ctx.fillStyle = "#182438"; ctx.fillRect(0,0,canvas.width,canvas.height);
        ctx.setTransform(zoom,0,0,zoom,offset.x,offset.y);
        ctx.strokeStyle = "#34465d"; ctx.lineWidth = 1;
        for(let x=0;x<=960;x+=30){ctx.beginPath();ctx.moveTo(x,0);ctx.lineTo(x,540);ctx.stroke();}
        for(let y=0;y<=540;y+=30){ctx.beginPath();ctx.moveTo(0,y);ctx.lineTo(960,y);ctx.stroke();}
        ctx.font = "16px sans-serif";
        for(const b of boxes){
            ctx.fillStyle = b.occupied ? "#245d72" : "#254936";
            ctx.fillRect(b.x,b.y,b.w,b.h);
            ctx.strokeStyle = b === selected ? "#facc15" : "#8ab8c5";
            ctx.lineWidth = b === selected ? 4 : 2;
            ctx.strokeRect(b.x,b.y,b.w,b.h);
            ctx.fillStyle="#ffffff";ctx.fillText(b.id,b.x+12,b.y+28);
            ctx.fillText(b.occupied?"Occupied":"Free",b.x+12,b.y+51);
        }
    }
    function point(e) {
        const r=canvas.getBoundingClientRect();
        return {x:(e.clientX-r.left)*canvas.width/r.width,y:(e.clientY-r.top)*canvas.height/r.height};
    }
    canvas.addEventListener("pointerdown",e=>{const p=point(e);drag={p,offset:{...offset},moved:false};canvas.setPointerCapture(e.pointerId);});
    canvas.addEventListener("pointermove",e=>{if(!drag)return;const p=point(e);const dx=p.x-drag.p.x,dy=p.y-drag.p.y;if(Math.hypot(dx,dy)>4)drag.moved=true;if(drag.moved){offset={x:drag.offset.x+dx,y:drag.offset.y+dy};draw();}});
    canvas.addEventListener("pointerup",e=>{if(!drag)return;if(!drag.moved){const p=point(e);const x=(p.x-offset.x)/zoom,y=(p.y-offset.y)/zoom;selected=boxes.find(b=>x>=b.x&&x<=b.x+b.w&&y>=b.y&&y<=b.y+b.h)||null;status.textContent=selected?selected.id+" selected":"No storage selected";}drag=null;draw();});
    canvas.addEventListener("pointercancel",()=>{drag=null;});
    document.querySelector("#zoom").addEventListener("input",e=>{zoom=Number(e.target.value);draw();});
    document.querySelector("#reset").addEventListener("click",()=>{zoom=1;offset={x:0,y:0};selected=null;document.querySelector("#zoom").value="1";status.textContent="View reset";draw();});
    draw();status.textContent="Canvas 2D ready — select or drag storage locations.";
}
