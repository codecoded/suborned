const get=id=>document.getElementById(id);
const stage=get("stage");
const start=new URLSearchParams(location.hash.slice(1));
const cameras=["squad","close","hands"];
let camera=cameras.includes(start.get("camera"))?start.get("camera"):"squad";
let ready=false, time=0, length=21.5;
let playing=!matchMedia("(prefers-reduced-motion: reduce)").matches, resume=false;
const initialTime=Number(start.get("t"));
if(start.has("t")&&Number.isFinite(initialTime)){time=Math.max(0,Math.min(length,initialTime));playing=false;}

function send(command){
    if(ready)stage.contentWindow.postMessage({type:"pose-command",command},location.origin);
}
function draw(){
    get("clock").value=time.toFixed(1)+" / "+length.toFixed(1)+" s";
    get("time").max=length;
    get("time").value=time;
    get("play").textContent=playing?"Pause":time>=length?"Replay":"Play";
    for(const id of cameras)get(id).setAttribute("aria-pressed",String(camera===id));
}
function seek(value){
    playing=false;time=Math.max(0,Math.min(length,value));
    send({time,play:false});draw();
}
function view(value){
    camera=value;
    send({camera});draw();
}
function toggle(){
    if(!playing&&time>=length)time=0;
    playing=!playing;send({time,play:playing});draw();
}
get("play").onclick=toggle;
get("back").onclick=()=>seek(time-1/30);
get("next").onclick=()=>seek(time+1/30);
get("time").oninput=e=>seek(Number(e.target.value));
get("speed").onchange=e=>send({rate:Number(e.target.value)});
for(const id of cameras)get(id).onclick=()=>view(id);
document.querySelectorAll("[data-time]").forEach(button=>button.onclick=()=>seek(Number(button.dataset.time)));
document.addEventListener("visibilitychange",()=>{
    if(document.hidden){resume=playing;if(playing){playing=false;send({play:false});}}
    else if(resume){playing=true;resume=false;send({play:true});}
    draw();
});
const loading=get("loading");
let timer;
function blocked(message){
    clearTimeout(timer);loading.hidden=false;loading.textContent=message+" ";
    const retry=document.createElement("button");retry.textContent="Retry stage";retry.onclick=load;loading.appendChild(retry);
}
function arm(){clearTimeout(timer);timer=setTimeout(()=>blocked("The stage stopped loading."),90000);}
function load(){
    ready=false;loading.hidden=false;loading.textContent="Loading Harbour Dispatch…";arm();
    stage.src="stage.html?study=docket&load="+Date.now();
}
addEventListener("message",e=>{
    if(e.origin!==location.origin||e.source!==stage.contentWindow)return;
    const m=e.data;
    if(m?.type==="stage-progress"){arm();return;}
    if(m?.type==="stage-error"){blocked(m.message);return;}
    if(m?.type==="stage-ready"){
        clearTimeout(timer);ready=true;loading.hidden=true;
        send({time,camera,rate:Number(get("speed").value),play:playing&&!document.hidden});
    }else if(m?.type==="pose"&&m.move==="docket"){
        time=m.time;length=m.duration;playing=m.playing;draw();
    }
});
draw();
load();
