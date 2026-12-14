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

const canvas=document.querySelector("#scene");
const status=document.querySelector("#status");
const gl2=canvas.getContext("webgl2");
const gl=gl2 || canvas.getContext("webgl");
if(!gl){
    status.textContent="WebGL unavailable. GPU, driver or browser policy may prevent rendering.";
} else {
    try {
        const vertex = gl2 ? `#version 300 es
in vec3 position; in vec3 color; out vec3 shade; uniform float angle;
void main(){float c=cos(angle),s=sin(angle);vec3 p=vec3(c*position.x+s*position.z,position.y,-s*position.x+c*position.z);p=vec3(p.x,0.866*p.y-0.5*p.z,0.5*p.y+0.866*p.z);gl_Position=vec4(p.x*0.56,p.y,p.z*0.5,1.0);shade=color;}`
        : `attribute vec3 position; attribute vec3 color; varying vec3 shade; uniform float angle;
void main(){float c=cos(angle),s=sin(angle);vec3 p=vec3(c*position.x+s*position.z,position.y,-s*position.x+c*position.z);p=vec3(p.x,0.866*p.y-0.5*p.z,0.5*p.y+0.866*p.z);gl_Position=vec4(p.x*0.56,p.y,p.z*0.5,1.0);shade=color;}`;
        const fragment=gl2 ? `#version 300 es
precision mediump float; in vec3 shade; out vec4 pixel; void main(){pixel=vec4(shade,1.0);}`
        : `precision mediump float; varying vec3 shade; void main(){gl_FragColor=vec4(shade,1.0);}`;
        function shader(kind,source){const sh=gl.createShader(kind);gl.shaderSource(sh,source);gl.compileShader(sh);if(!gl.getShaderParameter(sh,gl.COMPILE_STATUS))throw Error(gl.getShaderInfoLog(sh));return sh;}
        const program=gl.createProgram();gl.attachShader(program,shader(gl.VERTEX_SHADER,vertex));gl.attachShader(program,shader(gl.FRAGMENT_SHADER,fragment));gl.linkProgram(program);
        if(!gl.getProgramParameter(program,gl.LINK_STATUS))throw Error(gl.getProgramInfoLog(program));
        gl.useProgram(program);
        const vertices=[[-.55,-.55,-.55],[.55,-.55,-.55],[.55,.55,-.55],[-.55,.55,-.55],[-.55,-.55,.55],[.55,-.55,.55],[.55,.55,.55],[-.55,.55,.55]];
        const faces=[[0,1,2,3],[4,7,6,5],[0,4,5,1],[3,2,6,7],[0,3,7,4],[1,5,6,2]];
        const colors=[[.2,.65,.95],[.3,.85,.7],[.9,.55,.2],[.7,.45,.95],[.25,.5,.75],[.85,.75,.3]];
        const data=[];
        faces.forEach((face,i)=>{for(const n of [0,1,2,0,2,3])data.push(...vertices[face[n]],...colors[i]);});
        const buffer=gl.createBuffer();gl.bindBuffer(gl.ARRAY_BUFFER,buffer);gl.bufferData(gl.ARRAY_BUFFER,new Float32Array(data),gl.STATIC_DRAW);
        for(const [name,offset] of [["position",0],["color",12]]){const loc=gl.getAttribLocation(program,name);gl.enableVertexAttribArray(loc);gl.vertexAttribPointer(loc,3,gl.FLOAT,false,24,offset);}
        const angle=gl.getUniformLocation(program,"angle");
        gl.enable(gl.DEPTH_TEST);
        let rotation=0, running=true, lost=false, last=performance.now();
        function draw(){gl.viewport(0,0,canvas.width,canvas.height);gl.clearColor(.07,.12,.19,1);gl.clear(gl.COLOR_BUFFER_BIT|gl.DEPTH_BUFFER_BIT);gl.uniform1f(angle,rotation);gl.drawArrays(gl.TRIANGLES,0,36);}
        function tick(now){if(lost)return;if(running){rotation+=(Math.min(now-last,100)/1000)*Number(document.querySelector("#speed").value);draw();}last=now;requestAnimationFrame(tick);}
        document.querySelector("#toggle").addEventListener("click",e=>{running=!running;e.target.textContent=running?"Pause":"Resume";});
        canvas.addEventListener("webglcontextlost",e=>{e.preventDefault();lost=true;status.textContent="Graphics context lost. Restart application.";});
        draw();requestAnimationFrame(tick);
        status.textContent=(gl2?"WebGL 2":"WebGL 1")+" rendering ready.";
    } catch(e) {status.textContent="Graphics initialization failed: "+e.message;}
}
