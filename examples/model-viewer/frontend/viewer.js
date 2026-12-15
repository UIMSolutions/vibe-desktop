import * as THREE from "three";
import {OrbitControls} from "three/addons/controls/OrbitControls.js";
import {GLTFLoader} from "three/addons/loaders/GLTFLoader.js";
const token=location.hash.slice(1);
history.replaceState(null,"",location.pathname);
const status=document.querySelector("#status");
const details=document.querySelector("#details");
const viewport=document.querySelector("#viewport");
const buttons=["reset","rotate","wire"].map(id=>document.getElementById(id));
buttons.forEach(b=>b.disabled=true);
async function request(path){
    const res=await fetch(path,{headers:{"X-Desktop-Token":token}});
    if(!res.ok)throw Error("HTTP "+res.status);
    return res;
}
document.querySelector("#license").onclick=async()=>{
    try{details.textContent=await (await request("/api/licenses")).text();}
    catch(e){status.textContent=e.message;}
};
async function start(){
    const renderer=new THREE.WebGLRenderer({antialias:true});
    renderer.setPixelRatio(Math.min(window.devicePixelRatio||1,2));
    viewport.appendChild(renderer.domElement);
    const scene=new THREE.Scene();
    scene.background=new THREE.Color(0x182438);
    const camera=new THREE.PerspectiveCamera(45,1,.01,100);
    const controls=new OrbitControls(camera,renderer.domElement);
    controls.enableDamping=true;
    scene.add(new THREE.HemisphereLight(0xffffff,0x405066,2));
    const light=new THREE.DirectionalLight(0xffffff,3);light.position.set(4,6,3);scene.add(light);
    const manager=new THREE.LoadingManager();
    manager.setURLModifier(url=>{throw Error("External model resource denied: "+url);});
    const loader=new GLTFLoader(manager);
    const bytes=await (await request("/api/model")).arrayBuffer();
    const gltf=await loader.parseAsync(bytes,"");
    const model=gltf.scene;scene.add(model);
    model.traverse(o=>{if(o.isMesh&&!o.geometry.getAttribute("normal"))o.geometry.computeVertexNormals();});
    const bounds=new THREE.Box3().setFromObject(model);
    const center=bounds.getCenter(new THREE.Vector3()),size=bounds.getSize(new THREE.Vector3());
    const radius=Math.max(size.length(),.1);
    controls.target.copy(center);
    camera.position.copy(center).add(new THREE.Vector3(1,.7,1).multiplyScalar(radius));
    controls.update();controls.saveState();
    function resize(){const w=Math.max(viewport.clientWidth,1),h=Math.max(viewport.clientHeight,1);renderer.setSize(w,h,false);camera.aspect=w/h;camera.updateProjectionMatrix();}
    new ResizeObserver(resize).observe(viewport);resize();
    let wire=false;
    buttons[0].onclick=()=>controls.reset();
    buttons[1].onclick=()=>{controls.autoRotate=!controls.autoRotate;buttons[1].textContent=controls.autoRotate?"Stop rotation":"Auto rotate";};
    buttons[2].onclick=()=>{wire=!wire;model.traverse(o=>{if(o.isMesh)for(const m of (Array.isArray(o.material)?o.material:[o.material]))m.wireframe=wire;});};
    buttons.forEach(b=>b.disabled=false);
    renderer.domElement.addEventListener("webglcontextlost",e=>{e.preventDefault();renderer.setAnimationLoop(null);status.textContent="Graphics context lost. Restart application.";buttons.forEach(b=>b.disabled=true);});
    renderer.setAnimationLoop(()=>{controls.update();renderer.render(scene,camera);});
    status.textContent="GLB loaded — orbit, zoom and pan with the mouse.";
    details.textContent="Model bounds: "+size.toArray().map(n=>n.toFixed(2)).join(" × ")+" model units";
}
start().catch(e=>{status.textContent="Model viewer unavailable: "+e.message;});
