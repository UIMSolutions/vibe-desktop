(() => {
"use strict";
history.replaceState(null,"","/");
const $ = id => document.getElementById(id);
const pad = $("signature"), ctx = pad.getContext("2d");
let strokes = [], active = null;
function redraw() {
  ctx.clearRect(0,0,pad.width,pad.height);
  ctx.strokeStyle = ctx.fillStyle = "#182433"; ctx.lineWidth = 2; ctx.lineCap = "round"; ctx.lineJoin = "round";
  for (const stroke of strokes) {
    if (!stroke.length) continue;
    ctx.beginPath(); ctx.arc(stroke[0].x,stroke[0].y,1,0,Math.PI*2); ctx.fill();
    ctx.beginPath(); ctx.moveTo(stroke[0].x,stroke[0].y);
    for (const p of stroke.slice(1)) ctx.lineTo(p.x,p.y);
    ctx.stroke();
  }
}
function addPoint(e) {
  const r = pad.getBoundingClientRect();
  if (active.points.length >= 10000) return;
  active.points.push({x:Math.max(0,Math.min(pad.width,(e.clientX-r.left)*pad.width/r.width)),y:Math.max(0,Math.min(pad.height,(e.clientY-r.top)*pad.height/r.height))});
  redraw();
}
pad.addEventListener("pointerdown",e=>{
  if(active || e.button!==0 || strokes.length>=100) return;
  const points=[]; strokes.push(points); active={id:e.pointerId,points}; pad.setPointerCapture(e.pointerId); addPoint(e);
});
pad.addEventListener("pointermove",e=>{if(active?.id===e.pointerId)addPoint(e);});
for(const event of ["pointerup","pointercancel","lostpointercapture"])pad.addEventListener(event,e=>{if(active?.id===e.pointerId)active=null;});
$("undo").onclick=()=>{if(!active){strokes.pop();redraw();$("signature-data").value="";}};
$("clear").onclick=()=>{active=null;strokes=[];redraw();$("signature-data").value="";};
$("signature-export").onclick=()=>{$("signature-data").value=JSON.stringify({width:pad.width,height:pad.height,strokes});};
$("geo-file").onchange=async e=>{
 const canvas=$("geo"), g=canvas.getContext("2d"); g.clearRect(0,0,canvas.width,canvas.height);
 try{
 const f=e.target.files[0]; if(!f)return;
 if(f.size>2*1024*1024)throw Error("File too large");
 const data=JSON.parse(await f.text());
 const features=data.type==="FeatureCollection"?data.features:[data.type==="Feature"?data:{geometry:data}];
 if(!Array.isArray(features)||features.length>10000)throw Error("Invalid feature count");
 const points=features.map(f=>{const p=f.geometry;if(p?.type!=="Point"||!Array.isArray(p.coordinates))throw Error("Only Point geometry supported");const [lon,lat]=p.coordinates;if(!Number.isFinite(lon)||!Number.isFinite(lat)||Math.abs(lon)>180||Math.abs(lat)>90)throw Error("Invalid coordinates");return [lon,lat];});
 g.fillStyle="#206bc4";for(const [lon,lat] of points){g.beginPath();g.arc(8+(lon+180)/360*(canvas.width-16),8+(90-lat)/180*(canvas.height-16),4,0,Math.PI*2);g.fill();}
 $("geo-status").textContent=points.length+" points; schematic WGS84 preview, no basemap";
 }catch(err){$("geo-status").textContent=String(err);}
};
let stream, generation=0, pending=false;
function stop(){generation++;if(stream)stream.getTracks().forEach(t=>t.stop());stream=null;$("video").srcObject=null;}
$("start").onclick=async()=>{
 if(pending||stream)return;pending=true;const ticket=++generation;
 try{if(!navigator.mediaDevices?.getUserMedia)throw Error("Camera API unavailable");
 const acquired=await navigator.mediaDevices.getUserMedia({video:true,audio:false});
 if(ticket!==generation){acquired.getTracks().forEach(t=>t.stop());return;}
 stream=acquired;$("video").srcObject=stream;$("camera-status").textContent="Camera active";
 }catch(err){$("camera-status").textContent=String(err);}finally{pending=false;}
};
$("stop").onclick=()=>{stop();$("camera-status").textContent="Camera stopped";};
$("photo").onclick=()=>{const v=$("video"),c=$("photo-preview");if(!stream||!v.videoWidth||!v.videoHeight)return;const ratio=Math.min(1,1920/v.videoWidth,1080/v.videoHeight);c.width=Math.round(v.videoWidth*ratio);c.height=Math.round(v.videoHeight*ratio);c.getContext("2d").drawImage(v,0,0,c.width,c.height);};
window.addEventListener("pagehide",stop);
})();