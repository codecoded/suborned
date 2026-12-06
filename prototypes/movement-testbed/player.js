import * as T from "three";
import { GLTFLoader } from "three/addons/loaders/GLTFLoader.js";
import { RoomEnvironment } from "three/addons/environments/RoomEnvironment.js";
import { railPost } from "../camera-court/massing/public-railing.js";
import { grip, trimUV, transitFinish } from "../camera-court/massing/transit-trim.js";
import { stairSection } from "../camera-court/massing/stair-plan.js";

const el = id => document.getElementById(id);
const { study, glb } = JSON.parse(el("assets").textContent);
const stage = el("stage");
const canvas = stage.querySelector("canvas");
const scene = new T.Scene();
const camera = new T.PerspectiveCamera(29, 1, .05, 80);
const sideCamera = new T.OrthographicCamera(-3,3,1.55,-1.55,.05,80);
const state = { source: "hy", camera: "side", time: 0, playing: !matchMedia("(prefers-reduced-motion: reduce)").matches };
let renderer, model, mixer, clip, clockBefore;
let needsDraw = true;
const actions = new Map(), focus = new T.Vector3(), hips = new T.Vector3();
const marker = new T.Group();
const gridInk = 0xc7b993;

function mesh(geometry, material, at) {
    const object = new T.Mesh(geometry, material);
    object.position.set(...at);
    object.receiveShadow = true;
    scene.add(object);
    return object;
}

function floor() {
    mesh(new T.PlaneGeometry(70,70).rotateX(-Math.PI/2),
        new T.MeshStandardMaterial({color:0x233640,roughness:.88}), [0,-.115,0]);
    mesh(new T.BoxGeometry(4.8,.11,10),
        new T.MeshStandardMaterial({color:0x485656,roughness:.77}), [0,-.057,0]);
    const segments = [];
    for (let z = -4.5; z < 5; z += .5) {
        // Metre marks stay outside the course so palms and soles read clearly.
        const length = Number.isInteger(z) ? .27 : .13;
        segments.push([-2.36,.001,z],[-2.36+length,.001,z],[2.36,.001,z],[2.36-length,.001,z]);
    }
    const marks = new T.BufferGeometry().setFromPoints(segments.map(p=>new T.Vector3(...p)));
    scene.add(new T.LineSegments(marks,new T.LineBasicMaterial({color:gridInk})));
}

function galleryRail() {
    const r = study.rail, material = transitFinish();
    if (Math.abs(r.axisHeight - stairSection.railHeight) > .0001)
        throw new Error("Bake the study again for the current gallery rail height.");
    const kit = {put(geometry,x,y,z,color,options) {
        trimUV(geometry, options);
        const o = mesh(geometry,material,[x,y,z]);
        o.rotation.y = options.yaw ?? 0;
        o.castShadow = true;
    }};
    for (const [y,radius] of [[r.axisHeight,r.radius],[r.lowerHeight,r.lowerRadius]]) {
        const g = new T.CylinderGeometry(radius,radius,r.halfSpan*2,8).rotateZ(-Math.PI/2);
        kit.put(g,0,y,0,0,grip(r.halfSpan*2));
    }
    for (const x of [-1.45,1.45]) railPost(kit,x,0,0,r.axisHeight,1,0);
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
    const key = new T.DirectionalLight(0xffe5bf,2.5);
    key.position.set(-4,7,3);
    key.castShadow = true;
    key.shadow.mapSize.set(1024,1024);
    Object.assign(key.shadow.camera,{left:-6,right:6,bottom:-6,top:6,near:.1,far:22});
    key.shadow.camera.updateProjectionMatrix();
    key.shadow.normalBias = .011;
    scene.add(key);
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
function play(on) {
    state.playing = on;
    if (on) marker.visible = false;
    clockBefore = undefined;
    el("play").textContent = on ? "Pause" : "Play";
}
function seek(t) {
    const take = study.takes[state.source];
    state.time = T.MathUtils.clamp(t,0,take.duration);
    needsDraw = true;
    if (Math.abs(take.atRailS-state.time)>.0001) marker.visible=false;
    // Seeking the end of a repeating clip would wrap back to frame zero.
    clip.time = state.time;
    mixer.update(0);
    el("timeline").value = state.time;
    el("clock").value = state.time.toFixed(2) + " / " + take.duration.toFixed(2) + " s";
}
function inspectRail() {
    const take=study.takes[state.source];
    play(false); seek(take.atRailS);
    if (!take.bootCheck) return;
    const [boot,rail]=take.bootCheck.points.map(p=>new T.Vector3(...p));
    marker.children[0].position.copy(boot);
    marker.children[1].position.copy(rail);
    const connector=marker.children[2];
    connector.position.copy(boot).lerp(rail,.5);
    connector.scale.y=boot.distanceTo(rail);
    marker.visible=true;
    render();
}
function selectSource(id) {
    if (!study.takes[id]) return;
    state.source = id;
    marker.visible = false;
    choose(["hy","mocap"],id);
    const take = study.takes[id];
    mixer.stopAllAction();
    clip = actions.get(take.action);
    clip.reset().setLoop(T.LoopOnce,1).play();
    clip.clampWhenFinished = true;
    clip.paused = true;
    model.position.fromArray(take.stageOffset);
    el("timeline").max = take.duration;
    el("timeline").step = 1 / (4*take.fps);
    el("palm").textContent = take.rightPalmContactS.toFixed(2) + " s near grip";
    const margins = Object.values(take.bootClearanceM).filter(v => v !== null);
    const margin = Math.min(...margins);
    el("boot").textContent = !margins.length ? "didn’t cross" :
        Math.abs(margin*100).toFixed(1) + (margin < 0 ? " cm below rail" : " cm clear");
    seek(0);
    clockBefore = undefined;
}
function selectCamera(id) {
    state.camera = id;
    needsDraw = true;
    choose(["side","squad"],id);
}

function render() {
    const portrait = camera.aspect < 1;
    model.getObjectByName("Hips").getWorldPosition(hips);
    focus.set(0,.88,hips.z*(portrait ? .9 : .54));
    const lens = state.camera === "side" ? sideCamera : camera;
    if (lens===sideCamera) {
        const half=portrait ? 1.65 : 1.40;
        Object.assign(lens,{left:-half*camera.aspect,right:half*camera.aspect,top:half,bottom:-half});
        lens.position.set(-6.6,1.65,3.7);
    } else lens.position.set(-4.65,2.9,3.15);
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
        seek((state.time+delta) % take.duration);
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
    light(); floor(); galleryRail(); inspectionMarks();
    const bytes = Uint8Array.from(atob(glb),c=>c.charCodeAt(0));
    const asset = await new GLTFLoader().parseAsync(bytes.buffer,"");
    model = asset.scene;
    model.traverse(o=>{ if(o.isMesh) {o.castShadow=true; o.receiveShadow=true; o.frustumCulled=false;} });
    scene.add(model);
    mixer = new T.AnimationMixer(model);
    for (const a of asset.animations) actions.set(a.name,mixer.clipAction(a));
    for (const id of ["hy","mocap"]) {
        el(id).hidden = !study.takes[id];
        el(id).onclick = () => selectSource(id);
    }
    for (const id of ["side","squad"]) el(id).onclick = () => selectCamera(id);
    el("play").onclick = () => play(!state.playing);
    el("contact").onclick = inspectRail;
    el("timeline").oninput = e => {play(false); seek(Number(e.target.value));};
    document.addEventListener("keydown",e=>{
        if (["INPUT","SELECT","BUTTON"].includes(e.target.tagName)) return;
        if (e.code === "Space") { e.preventDefault(); play(!state.playing); }
        if (["ArrowLeft","ArrowRight"].includes(e.code)) {
            e.preventDefault(); play(false);
            seek(state.time+(e.code === "ArrowLeft" ? -1 : 1)/study.takes[state.source].fps);
        }
    });
    selectSource("hy");
    play(state.playing);
    new ResizeObserver(resize).observe(stage);
    resize();
    el("status").hidden = true;
    // Headless capture drives this same renderer and AnimationMixer at exact frame times.
    window.movementLab = { state, study, selectSource, selectCamera, play, inspectRail, seek(t){ seek(t);render(); },
        jointWorld(name){ return model.getObjectByName(name).getWorldPosition(new T.Vector3()).toArray(); } };
    requestAnimationFrame(frame);
}
start().catch(error => { el("status").textContent = error.message; console.error(error); });
