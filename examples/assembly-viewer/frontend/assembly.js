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
let picks=[], measureGroup=null, revision=0, capture=null, saving=false;
const measureMode=byId("measure-mode"), measurement=byId("measurement");
function clearMeasurement() {
    ++revision; picks=[]; capture=null; byId('measurement-save').disabled=true;
    if(measureGroup) {
        for(const child of [...measureGroup.children]) {
            measureGroup.remove(child);child.geometry.dispose();child.material.dispose();
        }
    }
    measurement.textContent=measureMode.value==="select"?"Messwerkzeug inaktiv":"Messpunkte auf sichtbaren Bauteilen auswählen.";
}
function worldPoints() {
    scene.updateMatrixWorld(true);
    return picks.map(p=>p.object.localToWorld(p.local.clone()));
}
async function refreshMeasurement() {
    const current=++revision;
    capture=null;byId('measurement-save').disabled=true;
    if(!measureGroup||!picks.length)return;
    for(const child of [...measureGroup.children]){
        measureGroup.remove(child);child.geometry.dispose();child.material.dispose();
    }
    if(picks.some(p=>!p.object.visible)){
        measurement.textContent="Messpunkte ausgeblendet.";return;
    }
    const points=worldPoints();
    for(const point of points){
        const marker=new THREE.Mesh(new THREE.SphereGeometry(.035,12,8),new THREE.MeshBasicMaterial({color:0xfacc15,depthTest:false}));
        marker.position.copy(point);marker.renderOrder=10;measureGroup.add(marker);
    }
    if(points.length>=2){
        const line=new THREE.Line(new THREE.BufferGeometry().setFromPoints(points),new THREE.LineBasicMaterial({color:0xfacc15,depthTest:false}));
        line.renderOrder=9;measureGroup.add(line);
    }
    const kind=measureMode.value, required=kind==="angle"?3:2;
    if(points.length!==required){measurement.textContent=points.length+" / "+required+" Messpunkte";return;}
    const scale=Number(byId("unit-scale").value);
    if(kind==="distance"&&(!Number.isFinite(scale)||scale<.000001||scale>1000000)){
        measurement.textContent="Ungültiger Maßstab.";return;
    }
    const body=new URLSearchParams({kind,a:JSON.stringify(points[0].toArray()),b:JSON.stringify(points[1].toArray())});
    if(required===3)body.set("c",JSON.stringify(points[2].toArray()));
    measurement.textContent="Berechnung …";
    try{
        const res=await fetch("/api/measure",{method:"POST",headers:{"X-Desktop-Token":token},body});
        if(!res.ok)throw Error("HTTP "+res.status);
        const result=await res.json();
        if(current!==revision)return;
        capture={kind,scale,explosion:Number(byId("explode").value),anchors:picks.map((p,i)=>({
            componentId:p.object.userData.partId,local:p.local.toArray(),world:points[i].toArray()
        }))};
        byId("measurement-save").disabled=saving;
        measurement.textContent=kind==="angle"?(result.value*180/Math.PI).toFixed(2)+"°":(result.value*scale).toFixed(3)+" mm (gesetzter Maßstab)";
    }catch(e){if(current===revision)measurement.textContent="Messung nicht möglich: "+e.message;}
}
async function registryRequest(path,body) {
    const options={headers:{"X-Desktop-Token":token}};
    if(body){options.method="POST";options.body=new URLSearchParams(body);}
    const res=await fetch(path,options);
    if(!res.ok)throw Error("HTTP "+res.status);
    return res;
}
async function refreshRegistry() {
    const protocol=await (await registryRequest("/api/measurements")).json();
    const list=byId("measurement-list");list.replaceChildren();
    for(const entry of protocol.measurements) {
        const row=document.createElement("div"),name=document.createElement("span"),remove=document.createElement("button");
        row.className="node";
        name.textContent=entry.name+": "+entry.value.toFixed(3)+" "+entry.unit;
        remove.textContent="Löschen";
        remove.addEventListener("click",async()=>{
            remove.disabled=true;
            try{await registryRequest("/api/measurements/remove",{id:entry.id});await refreshRegistry();}
            catch(e){byId("registry-status").textContent=e.message;remove.disabled=false;}
        });
        const editor=document.createElement("details"), summary=document.createElement("summary");
        const t=entry.tolerance;
        const statuses={withinLimits:"Innerhalb",belowLimit:"Untermaß",aboveLimit:"Übermaß"};
        summary.textContent=t ? statuses[t.status]+" · "+t.lowerLimit.toFixed(3)+" bis "+t.upperLimit.toFixed(3)+" "+entry.unit : "Toleranz festlegen";
        editor.append(summary);
        const fields={};
        for(const [key,label,value] of [["nominal","Sollmaß",t?.nominal??entry.value],["lower","Untere Abweichung",t?.lowerDeviation??0],["upper","Obere Abweichung",t?.upperDeviation??0]]) {
            const wrapper=document.createElement("label"),input=document.createElement("input");
            wrapper.textContent=label+" ("+entry.unit+") ";
            input.type="number";input.step="any";input.value=String(value);
            wrapper.append(input);editor.append(wrapper);fields[key]=input;
        }
        if(t){const delta=document.createElement("p");delta.textContent="Abweichung: "+t.deviation.toFixed(3)+" "+entry.unit;editor.append(delta);}
        const save=document.createElement("button"),clear=document.createElement("button");
        save.textContent="Toleranz speichern";clear.textContent="Toleranz entfernen";clear.disabled=!t;
        async function changeTolerance(action){
            save.disabled=true;clear.disabled=true;
            try{
                if(action==="set"&&Object.values(fields).some(input=>input.value===""||!Number.isFinite(Number(input.value))))throw Error("Alle Grenzwerte eingeben.");
                await registryRequest("/api/measurements/tolerance",{id:entry.id,action,unit:entry.unit,
                    nominal:fields.nominal.value,lower:fields.lower.value,upper:fields.upper.value});
                await refreshRegistry();byId("registry-status").textContent="Toleranz aktualisiert.";
            }catch(e){byId("registry-status").textContent=e.message;save.disabled=false;clear.disabled=!t;}
        }
        save.addEventListener("click",()=>void changeTolerance("set"));
        clear.addEventListener("click",()=>void changeTolerance("clear"));
        editor.append(save,clear);
        row.append(name,remove);list.append(row,editor);
    }
    byId("measurement-json").textContent=JSON.stringify(protocol,null,2);
}
byId("measurement-save").addEventListener("click",async()=>{
    if(!capture||saving)return;
    const name=byId("measurement-name").value.trim();
    if(!name){byId("registry-status").textContent="Messname erforderlich.";return;}
    const snapshot=capture;saving=true;byId("measurement-save").disabled=true;
    try{
        await registryRequest("/api/measurements",{name,kind:snapshot.kind,scale:String(snapshot.scale),
            explosion:String(snapshot.explosion),anchors:JSON.stringify(snapshot.anchors)});
        await refreshRegistry();byId("registry-status").textContent="Messung lokal gespeichert.";
    }catch(e){byId("registry-status").textContent=e.message;}
    finally{saving=false;byId("measurement-save").disabled=!capture;}
});
byId("measurement-export").addEventListener("click",async()=>{
    try{await refreshRegistry();byId("measurement-json").hidden=false;}
    catch(e){byId("registry-status").textContent=e.message;}
});
function pickMeasurement(hit){
    const object=parts.get(hit.object.userData.partId)?.mesh;
    if(!object)return;
    const required=measureMode.value==="angle"?3:2;
    if(picks.length===required)clearMeasurement();
    picks.push({object,local:object.worldToLocal(hit.point.clone())});
    void refreshMeasurement();
}
measureMode.addEventListener("change",clearMeasurement);
byId("measure-clear").addEventListener("click",clearMeasurement);
byId("unit-scale").addEventListener("change",()=>void refreshMeasurement());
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
    void refreshMeasurement();
}
function updateExplosion() {
    const factor=Number(byId("explode").value);
    for(const p of parts.values()) if(p.mesh) p.mesh.position.set(...p.explode.map(v=>factor*v));
    void refreshMeasurement();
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
    measureGroup=new THREE.Group();scene.add(measureGroup);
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
        if(hit){if(measureMode.value==='select')select(hit.object.userData.partId);else pickMeasurement(hit);}
    });
    renderer.domElement.addEventListener("webglcontextlost",e=>{
        e.preventDefault();renderer.setAnimationLoop(null);status.textContent="Grafikkontext verloren. Anwendung neu starten.";measureMode.disabled=true;clearMeasurement();
    });
    renderer.setAnimationLoop(()=>{controls.update();renderer.render(scene,camera);});
    applyVisibility();
    measureMode.disabled=false;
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
    await refreshRegistry();
}
start().catch(e=>{status.textContent="Initialisierung fehlgeschlagen: "+e.message;});
