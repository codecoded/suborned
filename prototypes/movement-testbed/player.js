import * as T from "three";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";
import { RoomEnvironment } from "three/addons/environments/RoomEnvironment.js";
import { railPost } from "../camera-court/massing/public-railing.js";
import { grip, trimUV, transitFinish } from "../camera-court/massing/transit-trim.js";
import { stairSection } from "../camera-court/massing/stair-plan.js";

import { bonnet, parapet } from "./fixtures.js";

const el = id => document.getElementById(id);
const { study, glb } = JSON.parse(el("assets").textContent);
const stage = el("stage");
const canvas = stage.querySelector("canvas");
const scene = new T.Scene();
const camera = new T.PerspectiveCamera(29, 1, .05, 80);
const sideCamera = new T.OrthographicCamera(-3,3,1.55,-1.55,.05,80);
const state = { source: "mocap", exercise: "bonnet", author: "mocap", finish: "running", camera: "side", time: 0, laps: 0, playing: !matchMedia("(prefers-reduced-motion: reduce)").matches };
let renderer, model, mixer, clip, clockBefore;
let needsDraw = true;
let inspectedTime, nextEdge;
const actions = new Map(), focus = new T.Vector3(), hips = new T.Vector3();
const marker = new T.Group();
const fixtures = {};
const runway = new T.Group();
const sun = new T.DirectionalLight(0xffe5bf,2.5);
const gridInk = 0xc7b993;

function mesh(geometry, material, at) {
    const object = new T.Mesh(geometry, material);
    object.position.set(...at);
    object.receiveShadow = true;
    scene.add(object);
    return object;
}

function floor() {
    scene.add(runway);
    runway.add(mesh(new T.PlaneGeometry(100,100).rotateX(-Math.PI/2),
        new T.MeshStandardMaterial({color:0x233640,roughness:.88}), [0,-.115,0]));
    runway.add(mesh(new T.BoxGeometry(4.8,.11,60),
        new T.MeshStandardMaterial({color:0x485656,roughness:.77}), [0,-.057,0]));
    const segments = [];
    for (let z = -30; z < 30; z += .5) {
        // Metre marks stay outside the course so palms and soles read clearly.
        const length = Number.isInteger(z) ? .27 : .13;
        segments.push([-2.36,.001,z],[-2.36+length,.001,z],[2.36,.001,z],[2.36-length,.001,z]);
    }
    const marks = new T.BufferGeometry().setFromPoints(segments.map(p=>new T.Vector3(...p)));
    runway.add(new T.LineSegments(marks,new T.LineBasicMaterial({color:gridInk})));
}

function galleryRail() {
    const r = study.rail, material = transitFinish();
    const group = new T.Group();
    scene.add(group);
    if (Math.abs(r.axisHeight - stairSection.railHeight) > .0001)
        throw new Error("Bake the study again for the current gallery rail height.");
    const kit = {put(geometry,x,y,z,color,options) {
        trimUV(geometry, options);
        const o = mesh(geometry,material,[x,y,z]);
        o.rotation.y = options.yaw ?? 0;
        o.castShadow = true;
        group.add(o);
    }};
    for (const [y,radius] of [[r.axisHeight,r.radius],[r.lowerHeight,r.lowerRadius]]) {
        const g = new T.CylinderGeometry(radius,radius,r.halfSpan*2,8).rotateZ(-Math.PI/2);
        kit.put(g,0,y,0,0,grip(r.halfSpan*2));
    }
    for (const x of [-1.45,1.45]) railPost(kit,x,0,0,r.axisHeight,1,0);
    return group;
}

function light() {
    scene.background = new T.Color(0x46575e);
    scene.fog = new T.FogExp2(0x46575e,.046);
    const room = new RoomEnvironment();
    const pmrem = new T.PMREMGenerator(renderer);
    scene.environment = pmrem.fromScene(room,.045).texture;
    scene.environmentIntensity = .48;
    room.dispose();
    pmrem.dispose();
    scene.add(new T.HemisphereLight(0xe3eff7,0xb49a79,1.05));
    const key = sun;
    key.position.set(-4,7,3);
    key.castShadow = true;
    key.shadow.mapSize.set(1024,1024);
    Object.assign(key.shadow.camera,{left:-6,right:6,bottom:-6,top:6,near:.1,far:22});
    key.shadow.camera.updateProjectionMatrix();
    key.shadow.normalBias = .011;
    scene.add(key,key.target);
}

function inspectionMarks() {
    // Two points on the measured frame: the sole vertex and the metal directly above it.
    for (const color of [0xff7049,0xffdc87]) {
        const dot = new T.Mesh(new T.SphereGeometry(.022,12,8),
            new T.MeshBasicMaterial({color,depthTest:false,depthWrite:false,toneMapped:false}));
        dot.renderOrder = 6;
        marker.add(dot);
    }
    const connector = new T.Mesh(new T.CylinderGeometry(.008,.008,1,8),
        new T.MeshBasicMaterial({color:0xffcf7e,depthTest:false,depthWrite:false,toneMapped:false}));
    connector.renderOrder = 5;
    marker.add(connector);
    scene.add(marker);
    marker.visible = false;
}

function choose(pair, active) {
    for (const id of pair) el(id).setAttribute("aria-pressed", String(id === active));
}
function metrics() {
    const take = study.takes[state.source];
    return take[state.exercise] ?? take;
}
function labelButton() {
    const take=study.takes[state.source];
    const end = state.time >= take.duration && !take.runLoop;
    el("play").textContent = state.playing ? "Pause" : end ? "Replay" : "Play";
}
function play(on) {
    const take = study.takes[state.source];
    if (on && state.time >= take.duration && !take.runLoop) seek(0);
    state.playing = on;
    if (on) marker.visible = false;
    clockBefore = undefined;
    labelButton();
}
function seek(t, laps=0) {
    const take = study.takes[state.source];
    state.laps = laps;
    model.position.z = take.stageOffset[2] + laps*(take.runLoop?.advanceM ?? 0);
    state.time = T.MathUtils.clamp(t,0,take.duration);
    needsDraw = true;
    if (Math.abs(inspectedTime-state.time)>.0001) marker.visible=false;
    clip.time = state.time;
    mixer.update(0);
    el("timeline").value = state.time;
    el("clock").value = laps ? (state.time+laps*take.runLoop.periodS).toFixed(2)+" s · running" :
        state.time.toFixed(2) + " / " + take.duration.toFixed(2) + " s";
    labelButton();
}
function advance(dt) {
    const take=study.takes[state.source], loop=take.runLoop;
    let time=state.time+dt, laps=state.laps;
    if(loop && time>=take.duration) {
        const wraps=1+Math.floor((time-take.duration)/loop.periodS);
        time-=wraps*loop.periodS;
        laps+=wraps;
    } else if(loop && laps && time<loop.startS) {
        const wraps=Math.min(laps,Math.ceil((loop.startS-time)/loop.periodS));
        time+=wraps*loop.periodS;
        laps-=wraps;
    }
    seek(time,laps);
}
function inspectRail() {
    const check=metrics();
    const edge=check.edges?.[nextEdge];
    play(false);
    inspectedTime=edge ? edge.time : check.atRailS;
    seek(inspectedTime);
    if (!check.bootCheck) return;
    const [subject,surface]=(edge?.points ?? check.bootCheck.points).map(p=>new T.Vector3(...p));
    if(edge) {
        nextEdge=nextEdge==="near" ? "far" : "near";
        el("contact").textContent=nextEdge==="near" ? "Near edge" : "Far edge";
    }
    marker.children[0].position.copy(subject);
    marker.children[1].position.copy(surface);
    const connector=marker.children[2], direction=surface.clone().sub(subject);
    connector.position.copy(subject).lerp(surface,.5);
    connector.scale.y=direction.length();
    if (direction.lengthSq()>1e-12)
        connector.quaternion.setFromUnitVectors(new T.Vector3(0,1,0),direction.normalize());
    marker.visible=true;
    render();
}
function movement(exercise) {
    return ["rail","bonnet","trunk"].includes(exercise) ? "vault" : exercise;
}
function available(move, exercise=state.exercise) {
    return Object.values(study.takes).filter(t=>t.move===move && (!t.surface || t.surface===exercise)
        && (!t.surfaces || t.surfaces.includes(exercise)));
}
function selectExercise(id) {
    const moves=available(movement(id),id);
    if (!moves.length) return;
    const author=id==="ascent" && state.exercise!==id && moves.some(t=>t.source==="mocap")
        ? "mocap" : state.author;
    const options=moves.filter(t=>t.source===author);
    const choices=options.length ? options : moves;
    const chosen=choices.find(t=>t.finish===state.finish) ?? choices.find(t=>t.finish==="running") ?? choices[0];
    state.exercise=id;
    selectSource(Object.keys(study.takes).find(k=>study.takes[k]===chosen));
}
function selectSource(id) {
    const take=study.takes[id];
    if(!take) return;
    if(take.surface) state.exercise=take.surface;
    if(take.surfaces && !take.surfaces.includes(state.exercise)) state.exercise=take.surfaces[0];
    if(take.move!==movement(state.exercise))
        state.exercise=take.move==="vault" ? "bonnet" : take.move;
    state.source=id;
    state.author=take.source;
    if(take.move==="vault") state.finish=take.finish;
    marker.visible=false;
    const options=available(take.move);
    for(const author of ["hy","mocap"]) el(author).hidden=!options.some(t=>t.source===author);
    choose(["hy","mocap"],take.source);
    el("exercise").value=state.exercise;
    el("finish").hidden=take.move!=="vault" || options.filter(t=>t.source===take.source).length<2;
    for(const opt of el("finish").options) opt.hidden=!options.some(t=>t.source===take.source && t.finish===opt.value);
    el("finish").querySelector('[value="raw"]').textContent=take.source==="hy" ? "Raw HY take" : "Original recording";
    el("finish").value=take.finish;
    el("replay").hidden=!take.runLoop;
    mixer.stopAllAction();
    clip=actions.get(take.action);
    clip.reset().setLoop(T.LoopOnce,1).play();
    clip.clampWhenFinished=true;
    clip.paused=true;
    model.position.fromArray(take.stageOffset);
    el("timeline").max=take.duration;
    el("timeline").step=1/(4*take.fps);
    const m=metrics();
    for(const [key,object] of Object.entries(fixtures))
        object.visible=(key===state.exercise || (key==="wall" && take.move!=="vault"));
    if(take.move==="vault") {
        fixtures[state.exercise].position.z=m.centerZ ?? 0;
        const name={rail:"Gallery rail · 1.03 m high",bonnet:"Bonnet-sized block · 1.20 m deep",trunk:"Parcel box · 0.60 m deep"};
        el("result").textContent=name[state.exercise];
        el("palmLabel").textContent=m.edges ? "Either palm" : "Right palm";
        el("palm").textContent=(m.eitherPalmContactS ?? m.rightPalmContactS).toFixed(2)+" s within 3 cm";
        el("bootLabel").textContent="Lowest boot";
        const margins=Object.values(m.bootClearanceM).filter(v=>v!==null);
        const clearance=Math.min(...margins);
        el("boot").textContent=!margins.length ? "didn’t cross" :
            Math.abs(clearance*100).toFixed(1)+(clearance<0 ? " cm through" : " cm clear");
        nextEdge="near";
        el("contact").textContent=m.edges ? "Near edge" : "At rail";
    } else {
        const missed=!take.hanging && Object.values(take.finalSoleToRoofM).every(h=>h<-.3);
        fixtures.wall.traverse(obj=>{
            if(!obj.isMesh) return;
            obj.material.transparent=missed;
            obj.material.opacity=missed ? .18 : 1;
            obj.material.depthWrite=!missed;
            obj.castShadow=!missed;
        });
        el("result").textContent=take.hanging ? "Lateral reach · Exchange Gallery" :
            missed ? "Generated attempt · missed roof" : "Street to roof · 2.30 m";
        el("contact").textContent="At ledge";
        el("palmLabel").textContent="Either palm";
        el("palm").textContent=take.lipContactS.toFixed(2)+" s at lip";
        el("bootLabel").textContent=take.hanging ? "Traverse" : "Peak boot overlap";
        el("boot").textContent=take.hanging ? Math.abs(take.lateralM*100).toFixed(0)+" cm" :
            (take.bootPenetrationM*100).toFixed(1)+" cm";
    }
    seek(0);
    clockBefore=undefined;
}
function selectCamera(id) {
    state.camera = id;
    needsDraw = true;
    choose(["side","squad"],id);
}

function render() {
    const portrait = camera.aspect < 1;
    model.getObjectByName("Hips").getWorldPosition(hips);
    const wall=study.takes[state.source].move!=="vault";
    const hanging=study.takes[state.source].hanging;
    const running = !!study.takes[state.source].runLoop;
    focus.set(hips.x*.8,wall ? Math.max(1.12,hips.y+.12) : .90,running ? hips.z : hips.z*(portrait ? .90 : .72));
    // Move an integral number of metres so the runway markings stay fixed underfoot.
    runway.position.z=Math.round(hips.z/10)*10;
    sun.position.z=hips.z+3;
    sun.target.position.z=hips.z;
    const lens = state.camera === "side" ? sideCamera : camera;
    if (lens===sideCamera) {
        const half=portrait ? 1.65 : 1.40;
        Object.assign(lens,{left:-half*camera.aspect,right:half*camera.aspect,top:half,bottom:-half});
        if(wall) lens.position.set(hanging ? -2.9 : -5.9,1.55,hanging ? -5.8 : -3.9);
        else if(running) lens.position.set(-7.1,1.05,.4);
        else lens.position.set(-6.6,1.65,3.7);
    } else lens.position.set(-4.65,3.5,wall ? -3.8 : 3.15);
    camera.fov = portrait ? 37 : 29;
    lens.position.add(focus);
    lens.lookAt(focus);
    lens.updateProjectionMatrix();
    renderer.render(scene,lens);
    needsDraw = false;
}
function resize() {
    const {width,height} = stage.getBoundingClientRect();
    renderer.setSize(width,height,false);
    camera.aspect = width/Math.max(1,height);
    if (model) render();
}
function frame(now) {
    if (state.playing && clockBefore !== undefined) {
        const take = study.takes[state.source];
        const delta = Math.min(.08,(now-clockBefore)/1000)*Number(el("speed").value);
        advance(delta);
        if (!take.runLoop && state.time >= take.duration) play(false);
    }
    clockBefore = now;
    if (needsDraw) render();
    requestAnimationFrame(frame);
}

async function start() {
    renderer = new T.WebGLRenderer({canvas,antialias:true,alpha:false});
    renderer.setPixelRatio(Math.min(devicePixelRatio,2));
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = T.PCFShadowMap;
    renderer.toneMapping = T.ACESFilmicToneMapping;
    renderer.toneMappingExposure = 1.03;
    light(); floor(); inspectionMarks();
    fixtures.rail=galleryRail();
    fixtures.bonnet=bonnet(scene,study.bonnet);
    fixtures.trunk=bonnet(scene,study.trunk);
    fixtures.wall=parapet(scene,study.wall);
    const bytes = Uint8Array.from(atob(glb),c=>c.charCodeAt(0));
    const asset = await new GLTFLoader().parseAsync(bytes.buffer,"");
    model = asset.scene;
    model.traverse(o=>{ if(o.isMesh) {o.castShadow=true; o.receiveShadow=true; o.frustumCulled=false;} });
    scene.add(model);
    mixer = new T.AnimationMixer(model);
    for (const a of asset.animations) actions.set(a.name,mixer.clipAction(a));
    for(const option of el("exercise").options)
        option.hidden=!available(movement(option.value),option.value).length;
    el("exercise").onchange=e=>selectExercise(e.target.value);
    el("finish").onchange=e=>{state.finish=e.target.value;selectExercise(state.exercise);};
    for(const id of ["hy","mocap"])
        el(id).onclick=()=>{state.author=id;selectExercise(state.exercise);};
    for (const id of ["side","squad"]) el(id).onclick = () => selectCamera(id);
    el("play").onclick = () => play(!state.playing);
    el("replay").onclick = () => {seek(0);play(true);};
    el("contact").onclick = inspectRail;
    el("timeline").oninput = e => {play(false); seek(Number(e.target.value));};
    document.addEventListener("keydown",e=>{
        if (["INPUT","SELECT","BUTTON"].includes(e.target.tagName)) return;
        if (e.code === "Space") { e.preventDefault(); play(!state.playing); }
        if (["ArrowLeft","ArrowRight"].includes(e.code)) {
            e.preventDefault(); play(false);
            advance((e.code === "ArrowLeft" ? -1 : 1)/study.takes[state.source].fps);
        }
    });
    selectExercise("bonnet");
    play(state.playing);
    new ResizeObserver(resize).observe(stage);
    resize();
    el("status").hidden = true;
    // Headless capture drives this same renderer and AnimationMixer at exact frame times.
    window.movementLab = { state, study, selectSource, selectExercise, selectCamera, play, inspectRail, seek(t){ seek(t);render(); },
        jointWorld(name){ return model.getObjectByName(name).getWorldPosition(new T.Vector3()).toArray(); } };
    requestAnimationFrame(frame);
}
start().catch(error => { el("status").textContent = error.message; console.error(error); });
