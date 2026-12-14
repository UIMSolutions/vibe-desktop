const token=location.hash.slice(1);
history.replaceState(null,"","/");
const headers={"X-Desktop-Token":token},$=id=>document.getElementById(id);
let products=[],selected="0",busy=false;
function select(p={id:"0",number:"",name:"",stock:0}){selected=p.id;$("number").value=p.number;$("name").value=p.name;$("stock").value=p.stock;$("delete").disabled=busy||selected==="0";}
function render(){
 $("count").textContent=products.length;
 $("stockTotal").textContent=products.reduce((a,p)=>a+p.stock,0);
 $("empty").textContent=products.filter(p=>p.stock===0).length;
 $("rows").replaceChildren();
 const q=$("search").value.toLowerCase();
 for(const p of products.filter(p=>(p.number+" "+p.name).toLowerCase().includes(q))){
  const tr=document.createElement("tr");
  for(const v of [p.number,p.name,p.stock]){const td=document.createElement("td");td.textContent=v;tr.append(td);}
  const td=document.createElement("td"),button=document.createElement("button");button.className="btn btn-sm";button.textContent="Edit";button.onclick=()=>select(p);td.append(button);tr.append(td);$("rows").append(tr);
 }
}
async function load(){const r=await fetch("/api/products",{headers});if(!r.ok)throw Error("Session or database unavailable");products=await r.json();render();}
async function mutate(path,data){
 if(busy)return;
 busy=true;$("save").disabled=true;$("delete").disabled=true;
 try{const r=await fetch(path,{method:"POST",headers,body:new URLSearchParams(data)});const message=await r.text();if(!r.ok)throw Error(message);await load();select();$("status").textContent=message;}
 catch(e){$("status").textContent=String(e);}
 finally{busy=false;$("save").disabled=false;$("delete").disabled=selected==="0";}
}
$("save").onclick=()=>mutate("/api/save",{id:selected,number:$("number").value,name:$("name").value,stock:$("stock").value});
$("delete").onclick=()=>{if(selected!=="0"&&confirm("Delete selected product?"))mutate("/api/delete",{id:selected});};
$("new").onclick=()=>select();
$("search").oninput=render;
load().catch(e=>$("status").textContent=String(e));
