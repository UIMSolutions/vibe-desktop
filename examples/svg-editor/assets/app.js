"use strict";
history.replaceState(null,"",location.pathname);
const ns="http://www.w3.org/2000/svg";
const scene=document.querySelector("#scene"),status=document.querySelector("#status");
let nodes=[],edges=[],selected=null,connecting=false,drag=null,nextId=1;
function element(type,attrs,parent=scene){const e=document.createElementNS(ns,type);for(const [k,v] of Object.entries(attrs))e.setAttribute(k,String(v));parent.appendChild(e);return e;}
function reset(){nodes=[{id:1,x:80,y:200,label:"Requirements"},{id:2,x:370,y:200,label:"Review"},{id:3,x:660,y:200,label:"Approval"}];edges=[{from:1,to:2},{from:2,to:3}];nextId=4;selected=null;connecting=false;drag=null;document.querySelector("#label").value="";document.querySelector("#output").textContent="";draw();}
function draw(){
 scene.replaceChildren();
 const defs=element("defs",{}),marker=element("marker",{id:"arrow",markerWidth:10,markerHeight:10,refX:9,refY:3,orient:"auto",markerUnits:"strokeWidth"},defs);
 element("path",{d:"M0 0 L9 3 L0 6 Z",fill:"#64748b"},marker);
 for(let x=0;x<=960;x+=30)element("line",{x1:x,y1:0,x2:x,y2:540,stroke:"#edf1f5"});
 for(let y=0;y<=540;y+=30)element("line",{x1:0,y1:y,x2:960,y2:y,stroke:"#edf1f5"});
 for(const edge of edges){const a=nodes.find(n=>n.id===edge.from),b=nodes.find(n=>n.id===edge.to);if(a&&b){const dx=b.x-a.x,dy=b.y-a.y;if(!dx&&!dy)continue;const t=1/Math.max(Math.abs(dx)/85,Math.abs(dy)/32);element("line",{x1:a.x+85+dx*t,y1:a.y+32+dy*t,x2:b.x+85-dx*t,y2:b.y+32-dy*t,stroke:"#64748b","stroke-width":2,"marker-end":"url(#arrow)"});}}
 for(const node of nodes){const g=element("g",{"data-id":node.id,transform:"translate("+node.x+" "+node.y+")"});element("rect",{width:170,height:64,rx:9,fill:node.id===selected?"#dceaff":"#e8f4f3",stroke:node.id===selected?"#2563eb":"#527e82","stroke-width":node.id===selected?3:2},g);const text=element("text",{x:85,y:37,"text-anchor":"middle",fill:"#182438","font-size":14},g);text.textContent=node.label.length>20?node.label.slice(0,19)+"…":node.label;}
}
function choose(id){selected=id;document.querySelector("#label").value=nodes.find(n=>n.id===id)?.label||"";draw();}
function point(e){const p=scene.createSVGPoint();p.x=e.clientX;p.y=e.clientY;return p.matrixTransform(scene.getScreenCTM().inverse());}
scene.addEventListener("pointerdown",e=>{const target=e.target.closest("[data-id]");if(!target)return;const id=Number(target.dataset.id);if(connecting){if(selected!==null&&selected!==id&&!edges.some(x=>x.from===selected&&x.to===id))edges.push({from:selected,to:id});connecting=false;status.textContent="Connection mode ended";choose(id);return;}choose(id);const n=nodes.find(x=>x.id===id),p=point(e);drag={id,dx:p.x-n.x,dy:p.y-n.y};scene.setPointerCapture(e.pointerId);});
scene.addEventListener("pointermove",e=>{if(!drag)return;const n=nodes.find(x=>x.id===drag.id);if(!n)return;const p=point(e);n.x=Math.max(0,Math.min(790,p.x-drag.dx));n.y=Math.max(0,Math.min(476,p.y-drag.dy));draw();});
for(const event of ["pointerup","pointercancel","lostpointercapture"])scene.addEventListener(event,()=>drag=null);
document.querySelector("#add").onclick=()=>{if(nodes.length>=50){status.textContent="50 step limit";return;}const id=nextId++;nodes.push({id,x:40+(id%5)*175,y:40+(id%6)*75,label:"Step "+id});choose(id);};
document.querySelector("#connect").onclick=()=>{if(selected===null){status.textContent="Select a source step first";return;}connecting=!connecting;status.textContent=connecting?"Select the destination step":"Connection cancelled";};
document.querySelector("#remove").onclick=()=>{nodes=nodes.filter(n=>n.id!==selected);edges=edges.filter(e=>e.from!==selected&&e.to!==selected);selected=null;connecting=false;draw();};
document.querySelector("#rename").onclick=()=>{const n=nodes.find(x=>x.id===selected),label=document.querySelector("#label").value.trim();if(n&&label){n.label=label.slice(0,40);draw();}};
document.querySelector("#reset").onclick=reset;
document.querySelector("#export").onclick=()=>document.querySelector("#output").textContent=JSON.stringify({nodes,edges},null,2);
reset();status.textContent="Select or drag a step.";
