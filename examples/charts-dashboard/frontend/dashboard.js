import * as echarts from "echarts/core";
import {BarChart,LineChart,PieChart} from "echarts/charts";
import {GridComponent,LegendComponent,TooltipComponent,TitleComponent} from "echarts/components";
import {CanvasRenderer} from "echarts/renderers";
echarts.use([BarChart,LineChart,PieChart,GridComponent,LegendComponent,TooltipComponent,TitleComponent,CanvasRenderer]);
const token=location.hash.slice(1);
history.replaceState(null,"",location.pathname);
const status=document.querySelector("#status");
async function request(path){const r=await fetch(path,{headers:{"X-Desktop-Token":token}});if(!r.ok)throw Error("HTTP "+r.status);return r;}
let data,main,detail,selected=0;
function renderDetail(){const completed=data.completed[selected],pending=Math.max(0,data.planned[selected]-completed);detail.setOption({title:{text:data.months[selected],left:"center"},tooltip:{trigger:"item",renderMode:"richText"},series:[{type:"pie",radius:["38%","68%"],data:[{name:"Completed",value:completed,itemStyle:{color:"#218a77"}},{name:"Pending",value:pending,itemStyle:{color:"#d5a148"}}]}]});}
function render(){const kind=document.querySelector("#kind").value;main.setOption({color:["#4875b0","#218a77"],legend:{top:8},tooltip:{trigger:"axis",renderMode:"richText"},grid:{left:55,right:25,bottom:40,top:50},xAxis:{type:"category",data:data.months},yAxis:{type:"value",min:0},series:[{name:"Planned",type:kind,data:data.planned},{name:"Completed",type:kind,data:data.completed}]},true);renderDetail();}
async function refresh(){try{data=await(await request("/api/metrics")).json();selected=0;render();status.textContent="Local metrics loaded";}catch(e){status.textContent="Dashboard error: "+e.message;}}
try{main=echarts.init(document.querySelector("#chart"));detail=echarts.init(document.querySelector("#detail"));main.on("click",e=>{if(data&&Number.isInteger(e.dataIndex)&&e.dataIndex>=0&&e.dataIndex<data.months.length){selected=e.dataIndex;renderDetail();}});new ResizeObserver(()=>{main.resize();detail.resize();}).observe(document.querySelector("main"));document.querySelector("#kind").onchange=()=>{if(data)render();};document.querySelector("#refresh").onclick=refresh;refresh();}catch(e){status.textContent="Chart initialization failed: "+e.message;}
document.querySelector("#license").onclick=async()=>{try{document.querySelector("#licenses").textContent=await(await request("/api/licenses")).text();}catch(e){status.textContent=e.message;}};
