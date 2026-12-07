import { bindReview } from "./notes.js";

const $ = id => document.getElementById(id);
const catalog = JSON.parse($("catalog").textContent);
const moves = catalog.groups.flatMap(([,entries]) => entries);
const sequences = catalog.groups.filter(([label])=>["Getaway car","Chair","Cover","Low cover"].includes(label))
    .map(([,entries])=>entries.map(([id])=>id));
function sequenceFor(id) { return sequences.find(group=>group.includes(id)); }
const cameras = { "Three-quarter":[38,11], "Front":[0,7], "Side":[90,6], "Rear":[180,8], "Squad":[32,38] };
const reduced = matchMedia("(prefers-reduced-motion: reduce)").matches;
const initial = { role:1, move:"stride_walk", compare:false, matched:false, props:true, loop:true,
    rate:1, yaw:38, pitch:11, zoom:1, play:!reduced, time:0 };
const stage = $("engine");
let state, ready=false, desiredTime=0, currentTime=0, currentTotal=0, duration=1, touring=false, tourCount=0;
let toastTimer, loadingTimeout, resumeOnVisible=false, scrubbing=false;
let sequence=null;

function angles(name,s) {
    if(name==="Three-quarter" && s.props){
        const first=sequenceFor(s.move)?.[0];
        if(first==="enter_car")return [58,24];
        if(first==="sit_down")return [54,12];
        if(first==="take_cover" || first==="low_enter")return [30,13];
    }
    const working=s.props && (s.move==="open_door" || (s.move==="special" && (s.role===2||s.compare)));
    return name==="Three-quarter" && working ? [132,15] : cameras[name];
}
function number(text, low, high, fallback) {
    if (text === null || text === "") return fallback;
    const value=Number(text);
    return Number.isFinite(value) ? Math.min(high,Math.max(low,value)) : fallback;
}
function readView(hash) {
    const p = new URLSearchParams(hash.replace(/^#/,""));
    const role = catalog.roles.findIndex(r => r.toLowerCase()===p.get("role"));
    const move = moves.find(([id])=>id===p.get("move"))?.[0] ?? initial.move;
    const s={...initial, role:role<0?initial.role:role, move, compare:p.get("mode")==="cell",
        matched:p.get("match")==="1", props:p.get("props")!=="0", loop:p.get("loop")!=="0",
        play:p.has("play")?p.get("play")==="1":initial.play,
        rate:[.25,.5,1,1.5,2].find(v=>v===Number(p.get("rate")))??1,
        yaw:number(p.get("yaw"),-360,360,38),pitch:number(p.get("pitch"),-4,65,11),
        zoom:number(p.get("zoom"),.7,1.75,1),time:number(p.get("t"),0,100,0),
        ...(p.has("at")?{absolute:number(p.get("at"),0,1e8,0)}:{})};
    if(!p.has("yaw") && !p.has("pitch"))[s.yaw,s.pitch]=angles("Three-quarter",s);
    return s;
}
function linkFor(s, time, exact) {
    const p = new URLSearchParams({role:catalog.roles[s.role].toLowerCase(),move:s.move});
    if(s.compare)p.set("mode","cell");
    if(s.matched)p.set("match","1");
    if(!s.props)p.set("props","0");
    if(!s.loop)p.set("loop","0");
    if(s.rate!==1)p.set("rate",s.rate);
    const defaults=angles("Three-quarter",s);
    if(s.yaw!==defaults[0] || s.pitch!==defaults[1]){
        p.set("yaw",s.yaw.toFixed(1));p.set("pitch",s.pitch.toFixed(1));
    }
    if(s.zoom!==1)p.set("zoom",s.zoom.toFixed(2));
    if(exact){
        p.set("t",time.toFixed(4));p.set("play","0");
        if(s.compare&&s.loop&&!s.matched)p.set("at",currentTotal.toFixed(4));
    }
    return "#"+p.toString();
}
function verb(role=state.role,id=state.move) {
    return id==="special" ? catalog.specials[role][0] : id;
}
function label(role=state.role,id=state.move) {
    return id==="special" ? catalog.specials[role][1] : moves.find(m=>m[0]===id)[1];
}
function expectedDuration() {
    const roles=state.compare&&!state.matched?catalog.roles:[catalog.roles[state.role]];
    return Math.max(...roles.map(role=>catalog.lengths[role][verb(catalog.roles.indexOf(role))]));
}
function send(command) {
    if(ready)stage.contentWindow.postMessage({type:"pose-command",command},location.origin);
}
function toast(message) {
    $("toast").textContent=message;
    clearTimeout(toastTimer);
    toastTimer=setTimeout(()=>$("toast").textContent="",2200);
}
function showTime(time) {
    currentTime=Math.min(duration,Math.max(0,time));
    $("scrub").max=duration;
    $("scrub").value=currentTime;
    $("clock").value=currentTime.toFixed(2)+" / "+duration.toFixed(2)+" s";
}
function stopTour() {
    if(touring || sequence)send({loop:state.loop});
    sequence=null;
    $("sequence").textContent="Play sequence";
    touring=false;
    $("tour").setAttribute("aria-pressed","false");
    $("tour").textContent="▷  Play all moves";
}
function paintPlay() {
    $("play").textContent=state.play?"Ⅱ":"▶";
    $("play").setAttribute("aria-label",state.play?"Pause":"Play");
}
function paintCamera() {
    for (const b of $("cameras").children) {
        const [y,p]=angles(b.textContent,state);
        b.setAttribute("aria-pressed",String(Math.abs(state.yaw-y)<.6 && Math.abs(state.pitch-p)<.6));
    }
    $("zoom").value=state.zoom;
}
function paint() {
    $("move-title").textContent=state.compare && state.move==="special"?"Role actions":label();
    for (const [i,b] of [...$("roster").children].entries()) b.setAttribute("aria-pressed",i===state.role);
    $("solo").setAttribute("aria-pressed",!state.compare);
    $("compare").setAttribute("aria-pressed",state.compare);
    $("captions").classList.toggle("compare",state.compare);
    $("captions").replaceChildren();
    for(const [i,name] of catalog.roles.entries()){
        if(!state.compare && state.role!==i)continue;
        const tag=document.createElement("div"),title=document.createElement("strong");
        tag.className="stage-label";title.textContent=name;tag.append(title);
        if(state.compare && state.move==="special"){const l=document.createElement("small");l.textContent=label(i);tag.append(l);}
        $("captions").append(tag);
    }
    for(const btn of $("library-list").querySelectorAll("button")){
        btn.textContent=label(state.role,btn.dataset.move);
        btn.setAttribute("aria-current",String(btn.dataset.move===state.move));
    }
    for(const option of $("move-select").options)option.text=label(state.role,option.value);
    $("move-select").value=state.move;
    $("inventory-count").textContent=Object.keys(catalog.lengths[catalog.roles[state.role]]).length+" moves";
    $("speed").value=state.rate<1?String(state.rate).slice(1):String(state.rate);
    $("loop").setAttribute("aria-pressed",state.loop);
    $("matched").checked=state.matched;
    $("match-option").hidden=!state.compare;
    $("props").checked=state.props;
    $("sequence").hidden=!sequenceFor(state.move);
    $("prop-option").hidden=!sequenceFor(state.move) && state.move!=="open_door" && !(state.move==="special"&&(state.compare||state.role===2));
    const fixerWalk=!state.compare && catalog.roles[state.role]==="Fixer" && ["walk","stride_walk"].includes(state.move);
    $("take-info").textContent=fixerWalk?"Adobe Mixamo · Standard Walk":
        sequenceFor(state.move)?"Showcase study · Adobe Mixamo":
        ["walk_fire","run_fire"].includes(state.move)?"Showcase study · Handover stride and recoil":
        state.move==="watch"?"Discreetly follow someone with your gaze.":
        ["walk","walk_armed"].includes(state.move)?"Original rig take.":
        state.move==="special"&&state.role===3?"Enforcer’s take-hold gesture.": "Handover game clips";
    paintCamera();paintPlay();
}
function select(patch,{tour=false,save=true}={}) {
    if(!tour)stopTour();
    const changed=(patch.role!==undefined && patch.role!==state.role)||(patch.move!==undefined && patch.move!==state.move);
    if(changed && patch.time===undefined)patch={...patch,time:0};
    const [yaw,pitch]=angles("Three-quarter",state);
    if(patch.yaw===undefined && state.yaw===yaw && state.pitch===pitch){
        const [nextYaw,nextPitch]=angles("Three-quarter",{...state,...patch});
        if(yaw!==nextYaw || pitch!==nextPitch)patch={...patch,yaw:nextYaw,pitch:nextPitch};
    }
    Object.assign(state,patch);
    duration=expectedDuration();
    if(patch.time!==undefined){
        desiredTime=Math.min(duration,Math.max(0,patch.time));
        currentTotal=patch.absolute??desiredTime;
        if(patch.absolute===undefined)delete state.absolute;
    }
    showTime(patch.time===undefined?currentTime:desiredTime);
    paint();
    if(ready)send(patch);
    if(save)history.replaceState(null,"",linkFor(state,currentTime,false));
}
function setTime(time) { select({time:Math.min(duration,Math.max(0,time)),play:false},{save:false}); }
function stepFrame(direction) {
    if(state.compare && state.loop && !state.matched){
        const absolute=Math.max(0,currentTotal+direction/30);
        select({absolute,time:absolute%duration,play:false},{save:false});
    } else setTime(currentTime+direction/30);
}
function setCamera(patch, persist=true) {
    Object.assign(state,patch);paintCamera();send(patch);
    if(persist)history.replaceState(null,"",linkFor(state,currentTime,false));
}
function openPose(hash) {
    const next=readView(hash);stopTour();
    select(next,{save:false});history.replaceState(null,"",hash);
}
function createControls() {
    for(const [i,name] of catalog.roles.entries()){
        const b=document.createElement("button"),img=document.createElement("img"),s=document.createElement("b");
        img.src=name.toLowerCase()+"_cameo.png";img.alt="";s.textContent=name;
        b.append(img,s);b.onclick=()=>select({role:i});$("roster").append(b);
    }
    for(const [group,entries] of catalog.groups){
        const section=document.createElement("section"),title=document.createElement("h3"),options=document.createElement("optgroup");
        section.className="group";title.textContent=group;options.label=group;section.append(title);
        for(const [id,name] of entries){
            const b=document.createElement("button");b.dataset.move=id;b.textContent=name;b.onclick=()=>select({move:id,time:0});
            section.append(b);options.append(new Option(name,id));
        }
        $("library-list").append(section);$("move-select").append(options);
    }
    for(const name of Object.keys(cameras)){
        const b=document.createElement("button");b.textContent=name;b.onclick=()=>{
            const [yaw,pitch]=angles(name,state);setCamera({yaw,pitch,zoom:1});
        };
        $("cameras").append(b);
    }
}
function fail(message) {
    ready=false;clearTimeout(loadingTimeout);
    $("loading").hidden=false;$("progress").hidden=true;$("loading-title").textContent="Stage unavailable";
    $("loading-info").textContent=message;$("retry").hidden=false;
}
function loadStage() {
    ready=false;$("loading").hidden=false;$("progress").hidden=false;$("progress").removeAttribute("value");
    $("loading-title").textContent="Loading the stage";$("loading-info").textContent="Opening Godot…";$("retry").hidden=true;
    stage.src="stage.html?pack="+catalog.revision;
    clearTimeout(loadingTimeout);
    loadingTimeout=setTimeout(()=>{if(!ready){$("retry").hidden=false;$("loading-info").textContent="Still loading. You can retry the stage.";}},65000);
}
function runTour() {
    if(touring){stopTour();return;}
    stopTour();
    touring=true;tourCount=0;
    $("tour").setAttribute("aria-pressed","true");$("tour").textContent="■  Stop tour";
    select({move:moves[0][0],time:0,play:true},{tour:true});
    send({loop:true});
}
function nextTourMove() {
    tourCount++;
    if(tourCount>=moves.length){
        stopTour();select({play:false,time:duration,loop:state.loop});toast("All "+moves.length+" moves reviewed.");return;
    }
    select({move:moves[tourCount][0],play:true,time:0},{tour:true});
    send({loop:true});
    const list=$("library-list"),row=list.querySelector("[aria-current='true']");
    if(list.clientHeight && row){
        const d=row.getBoundingClientRect(),bounds=list.getBoundingClientRect();
        if(d.bottom>bounds.bottom)list.scrollTop+=d.bottom-bounds.bottom;
        else if(d.top<bounds.top)list.scrollTop-=bounds.top-d.top;
    }
}
state=readView(location.hash);
createControls();duration=expectedDuration();desiredTime=state.time;showTime(desiredTime);paint();
addEventListener("message",event=>{
    if(event.origin!==location.origin || event.source!==stage.contentWindow)return;
    const d=event.data;
    if(d?.type==="stage-ready"){
        clearTimeout(loadingTimeout);ready=true;$("loading").hidden=true;
        send({...state,time:desiredTime,play:state.play&&!document.hidden,loop:sequence?false:touring||state.loop});
    }else if(d?.type==="stage-progress"&&!ready){
        if(d.fraction>0){$("progress").value=Math.min(1,d.fraction);$("loading-info").textContent=d.fraction>=.995?"Preparing the characters…":Math.round(d.fraction*100)+"% downloaded";}
    }else if(d?.type==="stage-error")fail(d.message);
    else if(d?.type==="pose" && d.move===state.move && d.role===state.role){
        duration=d.duration;
        if(!scrubbing){showTime(d.time);desiredTime=currentTime;currentTotal=d.total;}
        if(d.ended && sequence){
            const next=sequence[sequence.indexOf(state.move)+1];
            if(next){select({move:next,time:0,play:true},{tour:true});return;}
            stopTour();
        }
        if(d.ended){state.play=false;paintPlay();}
        if(touring && d.playing && d.total>=duration*Math.ceil(2.2/duration))nextTourMove();
    }
});
function togglePlay(){select({play:!state.play});}
$("sequence").onclick=()=>{
    if(sequence){select({play:false});return;}
    stopTour();
    sequence=sequenceFor(state.move);
    if(!sequence)return;
    $("sequence").textContent="Stop sequence";
    select({move:sequence[0],time:0,play:true},{tour:true});
    send({loop:false});
};
$("tour").onclick=runTour;$("retry").onclick=loadStage;$("play").onclick=togglePlay;
$("solo").onclick=()=>select({compare:false});$("compare").onclick=()=>select({compare:true});
$("move-select").onchange=e=>select({move:e.target.value,time:0});
$("speed").onchange=e=>select({rate:Number(e.target.value)});
$("loop").onclick=()=>select({loop:!state.loop});
$("matched").onchange=e=>select({matched:e.target.checked,time:currentTime});
$("props").onchange=e=>select({props:e.target.checked});
$("zoom").oninput=e=>setCamera({zoom:Number(e.target.value)});
$("back").onclick=()=>stepFrame(-1);$("forward").onclick=()=>stepFrame(1);
$("scrub").onpointerdown=()=>{scrubbing=true;};
$("scrub").oninput=e=>setTime(Number(e.target.value));
addEventListener("pointerup",()=>{scrubbing=false;});addEventListener("pointercancel",()=>{scrubbing=false;});
let drag;
$("orbit").onpointerdown=e=>{if(e.button!==0)return;drag=[e.pointerId,e.clientX,e.clientY];e.target.setPointerCapture(e.pointerId);};
$("orbit").onpointermove=e=>{
    if(!drag||e.pointerId!==drag[0])return;
    setCamera({yaw:((state.yaw-(e.clientX-drag[1])*.32+540)%360)-180,pitch:Math.min(65,Math.max(-4,state.pitch+(e.clientY-drag[2])*.24))},false);
    drag=[e.pointerId,e.clientX,e.clientY];
};
$("orbit").onlostpointercapture=()=>{if(drag){drag=null;setCamera({});}};
addEventListener("hashchange",()=>openPose(location.hash));
addEventListener("keydown",e=>{
    if(document.querySelector("dialog[open]")||/INPUT|SELECT|TEXTAREA|BUTTON|A/.test(e.target.tagName)||e.metaKey||e.ctrlKey||e.altKey)return;
    if(e.code==="Space"){e.preventDefault();togglePlay();}
    if(e.key===",")stepFrame(-1);
    if(e.key===".")stepFrame(1);
});
document.addEventListener("visibilitychange",()=>{
    if(document.hidden){resumeOnVisible=state.play;send({play:false});}
    else if(resumeOnVisible&&state.play){resumeOnVisible=false;send({play:true});}
});
const poseLink=()=>linkFor(state,currentTime,true);
$("copy").onclick=async()=>{
    const url=new URL(poseLink(),location.href).href;
    try{await navigator.clipboard.writeText(url);toast("Pose link copied");}
    catch{prompt("Copy this pose link",url);}
};
bindReview({$,toast,openPose,poseLink,pause:()=>select({time:currentTime,absolute:currentTotal,play:false},{save:false}),
    context:()=>({role:catalog.roles[state.role],move:label(),time:currentTime,compare:state.compare,revision:catalog.revision})});
const entry=new URLSearchParams(location.hash.slice(1));
if(entry.get("tour")==="1")runTour();
else if(entry.get("sequence")==="1" && state.play && sequenceFor(state.move))$("sequence").click();
loadStage();
