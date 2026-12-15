import * as THREE from "three";
import { OrbitControls } from "three/addons/controls/OrbitControls.js";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";

const token=location.hash.slice(1);
history.replaceState(null,"",location.pathname);
const byId=id=>document.getElementById(id);
const status=byId("status");
const parts=new Map(), rows=new Map(), objects=new Map();
let graph=[];
let selected=null, renderer=null, camera=null, controls=null, scene=null;
let isolated=false;
function select(id) {
    selected=parts.get(id)||null;
    for(const [key,p] of parts) {
        rows.get(key).classList.toggle("selected",key===id);
        if(p.mesh) {
            p.mesh.traverse(o=>{
                if(!o.isMesh)return;
                for(const m of (Array.isArray(o.material)?o.material:[o.material])) {
                    if(m.emissive){m.emissive.setHex(key===id?0x655000:0);m.emissiveIntensity=key===id?0.7:0;}
                }
            });
        }
    }
    byId("isolate").disabled=!selected||!renderer;
    const dl=byId("details");dl.replaceChildren();
    if(selected) for(const [label,value] of [["ID",selected.id],["Teilenummer",selected.number],["Bezeichnung",selected.name],["Material",selected.material]]) {
        const dt=document.createElement("dt"),dd=document.createElement("dd");
        dt.textContent=label;dd.textContent=value;dl.append(dt,dd);
    }
    if(isolated) applyVisibility();
}
function applyVisibility() {
    for(const p of parts.values()) {
        const visible=p.visible&&(!isolated||p===selected);
        if(p.mesh) p.mesh.visible=visible;
    }
}
function updateExplosion() {
    const factor=Number(byId("explode").value);
    for(const p of parts.values()) if(p.mesh) p.mesh.position.set(...p.explode.map(v=>factor*v));
}
function resetCamera() {
    if(!camera)return;
    camera.position.set(6,4,7);controls.target.set(0,0,0);controls.update();
}
async function setupGraphics() {
    const host=byId("viewport");
    renderer=new THREE.WebGLRenderer({antialias:true});
    renderer.setPixelRatio(Math.min(window.devicePixelRatio||1,2));
    host.append(renderer.domElement);
    scene=new THREE.Scene();scene.background=new THREE.Color(0x101827);
    camera=new THREE.PerspectiveCamera(42,1,.1,100);
    controls=new OrbitControls(camera,renderer.domElement);controls.enableDamping=true;
    scene.add(new THREE.HemisphereLight(0xffffff,0x4d637a,2));
    const key=new THREE.DirectionalLight(0xffffff,3);key.position.set(5,8,6);scene.add(key);
    const grid=new THREE.GridHelper(16,16,0x53667f,0x304258);grid.position.y=-2.3;scene.add(grid);
    for(const node of graph) {
        const object=new THREE.Group();
        object.matrix.fromArray(node.local);
        object.matrixAutoUpdate=false;
        const parent=node.parentId?objects.get(node.parentId):scene;
        if(!parent)throw Error("Invalid scene parent");
        parent.add(object);objects.set(node.id,object);
    }
    const manager=new THREE.LoadingManager();
    manager.setURLModifier(()=>{throw Error("External model resource denied");});
    const loader=new GLTFLoader(manager), cache=new Map();
    const references=new Map(graph.map(n=>[n.id,n.modelResource]));
    let fallbackCount=0;
    for(const p of parts.values()) {
        const ref=references.get(p.id);
        const wrapper=new THREE.Group();
        let visual=null;
        if(ref) {
            try {
                if(!/^[A-Za-z0-9_-]{1,80}$/.test(ref))throw Error("Invalid model ID");
                if(!cache.has(ref)) cache.set(ref,(async()=>{
                    const response=await fetch("/api/models/"+encodeURIComponent(ref),{headers:{"X-Desktop-Token":token}});
                    if(!response.ok)throw Error("Model HTTP "+response.status);
                    const gltf=await loader.parseAsync(await response.arrayBuffer(),"");
                    gltf.scene.traverse(o=>{if(o.isMesh&&!o.geometry.getAttribute("normal"))o.geometry.computeVertexNormals();});
                    return gltf.scene;
                })());
                visual=(await cache.get(ref)).clone(true);
                visual.traverse(o=>{
                    if(o.isMesh)o.material=Array.isArray(o.material)?o.material.map(m=>m.clone()):o.material.clone();
                });
            } catch (_) {fallbackCount++;}
        }
        if(!visual)visual=new THREE.Mesh(new THREE.BoxGeometry(...p.size),new THREE.MeshStandardMaterial({color:p.color,roughness:.65}));
        wrapper.add(visual);
        wrapper.traverse(o=>{o.userData.partId=p.id;});
        p.mesh=wrapper;objects.get(p.id).add(wrapper);
    }
    updateExplosion();resetCamera();
    const resize=()=>{const w=Math.max(host.clientWidth,1),h=Math.max(host.clientHeight,1);renderer.setSize(w,h,false);camera.aspect=w/h;camera.updateProjectionMatrix();};
    const observer=new ResizeObserver(resize);observer.observe(host);resize();
    const ray=new THREE.Raycaster(), point=new THREE.Vector2();
    let down=null;
    renderer.domElement.addEventListener("pointerdown",e=>{down=[e.clientX,e.clientY];});
    renderer.domElement.addEventListener("pointerup",e=>{
        if(!down||Math.hypot(e.clientX-down[0],e.clientY-down[1])>5){down=null;return;}
        down=null;
        const r=renderer.domElement.getBoundingClientRect();
        point.set((e.clientX-r.left)/r.width*2-1,-((e.clientY-r.top)/r.height)*2+1);
        ray.setFromCamera(point,camera);
        const hit=ray.intersectObjects([...parts.values()].map(p=>p.mesh).filter(m=>m.visible),true)[0];
        if(hit)select(hit.object.userData.partId);
    });
    renderer.domElement.addEventListener("webglcontextlost",e=>{
        e.preventDefault();renderer.setAnimationLoop(null);status.textContent="Grafikkontext verloren. Anwendung neu starten.";
    });
    renderer.setAnimationLoop(()=>{controls.update();renderer.render(scene,camera);});
    applyVisibility();
    return fallbackCount;
}
async function start() {
    const response=await fetch("/api/assembly",{headers:{"X-Desktop-Token":token}});
    if(!response.ok)throw Error("HTTP "+response.status);
    const assembly=await response.json();
    const bomResponse=await fetch("/api/bom",{headers:{"X-Desktop-Token":token}});
    if(!bomResponse.ok)throw Error("BOM HTTP "+bomResponse.status);
    const lines=await bomResponse.json();
    const sceneResponse=await fetch("/api/scene",{headers:{"X-Desktop-Token":token}});
    if(!sceneResponse.ok)throw Error("Scene HTTP "+sceneResponse.status);
    graph=await sceneResponse.json();
    const tree=byId("tree"),bom=byId("bom");
    const title=document.createElement("strong");title.textContent=assembly.name;tree.append(title);
    for(const group of assembly.groups) {
        const section=document.createElement("details");section.open=true;
        const summary=document.createElement("summary");summary.textContent=group.name;section.append(summary);tree.append(section);
        for(const item of group.parts) {
            const p={...item,visible:true,mesh:null};parts.set(p.id,p);
            const row=document.createElement("div");row.className="node";
            const check=document.createElement("input");check.type="checkbox";check.checked=true;check.setAttribute("aria-label",p.name+" anzeigen");
            check.addEventListener("change",()=>{p.visible=check.checked;applyVisibility();});
            const button=document.createElement("button");button.textContent=p.name;button.addEventListener("click",()=>select(p.id));
            row.append(check,button);section.append(row);rows.set(p.id,button);
        }
    }
    for(const {number,quantity} of lines) {
        const tr=document.createElement("tr");
        for(const value of [number,quantity]){const td=document.createElement("td");td.textContent=value;tr.append(td);}
        bom.append(tr);
    }
    try {const fallback=await setupGraphics();status.textContent="Baugruppe bereit · "+parts.size+" Komponenten"+(fallback?" · "+fallback+" Modell-Fallback(s)":"");}
    catch(error){renderer=null;status.textContent="3D nicht verfügbar: "+error.message+". Produktstruktur und Stückliste bleiben nutzbar.";}
    byId("explode").addEventListener("input",updateExplosion);
    byId("reset").addEventListener("click",()=>{byId("explode").value="0";updateExplosion();resetCamera();});
    byId("isolate").addEventListener("click",()=>{isolated=!!selected;applyVisibility();});
    byId("show").addEventListener("click",()=>{isolated=false;for(const p of parts.values())p.visible=true;for(const row of tree.querySelectorAll("input"))row.checked=true;applyVisibility();});
    select(parts.keys().next().value);
}
start().catch(e=>{status.textContent="Initialisierung fehlgeschlagen: "+e.message;});
