import * as T from "three";
import { office, plots, signalCrossings, tactileLandings } from "./plan.js";
import { rocketCrossings } from "./terraces.js";
import { raisedEntrances, rocketMarket } from "./raised-frontages.js";
import { streetDining } from "./street-dining.js";
import { batch, paint as p, cyl, floorFinish } from "./kit.js";
import { localTowers, parcels, skylineSites } from "./tower-sites.js";
import { tower } from "./towers.js";
import { frontages } from "./street-buildings.js";
import { streetWall } from "./neighbour-buildings.js";
import { lyricCinema, pneumaticPost } from "./orbit-buildings.js";
import { palmHouse, gardenPaving } from "./palm-house.js";
import { apronCrossings } from "./orbit-plan.js";
import { skytrainWorks } from "./skytrain-works.js";
import { crownSquare } from "./crown-square.js";
import { infrastructure } from "./decks.js";

import { radiogram } from "./broadcast-quarter.js";
import { lidoArchitecture } from "./tidal-quarter.js";
import { zephyrArchitecture } from "./zephyr-hall.js";

import { quarterEdges } from "./quarter-edges.js";
import { quarterFrontages } from "./quarter-frontages.js";
import { outerQuays } from "./outer-quays.js";

function studyCrossings(k) {
    for (const c of signalCrossings.filter((g) => g.road === "orbit-walk")) {
        for (const s of [-1, 1]) {
            for (let t = -5; t <= 5; t += 2)
                k.block(c.at[0] + t, -0.138, c.at[1] + s * (c.width / 2 - 0.13), 0.3, 0.02, 0.14, p.cap, 0.04, floorFinish.metal);
        }
    }
    for (const [left, z, w, d] of rocketCrossings) {
        for (const x of [left, left + w])
            for (let along = 1; along < d; along += 1.85)
                k.put(cyl(0.12, 0.13, 0.045, 10), x, -0.126, z + along, p.brass, floorFinish.metal);
    }
    for (const [x, z, w, d] of apronCrossings) {
        for (const line of [z, z + d])
            for (let xx = x + 1; xx < x + w - 0.5; xx += 1.82)
                k.put(cyl(0.12, 0.13, 0.04, 10), xx, -0.125, line, p.brass, floorFinish.metal);
    }
}

function streets(k, originalFountain, liveCrossings) {
    k.section?.("city_ground");
    k.put(new T.PlaneGeometry(2850, 2750).rotateX(-Math.PI / 2), -140, -.49, -100, 0xa79a83, floorFinish.ground);
    k.section?.("carriageway");
    for (const road of office.roads) {
        for (let i = 1; i < road.path.length; i++) {
            const [x, z] = road.path[i - 1],
                [xx, zz] = road.path[i];
            const len = Math.hypot(xx - x, zz - z),
                yaw = Math.atan2(xx - x, zz - z);
            k.block((x + xx) / 2, -0.28, (z + zz) / 2, road.width, 0.26, len + road.width * 0.5, p.road, 0, { yaw });
        }
    }
    // The rolled asphalt shoulder follows each kerb, including its rounded
    // corners. At the road join it sits just below the running surface.
    for (const [x, z, w, d] of plots)
        k.block(x+w/2,-.205,z+d/2,w+1.3,.08,d+1.3,p.road,1.55);
    k.section?.("sidewalk");
    for (const plot of plots) {
        const [x, z, w, d] = plot;
        k.block(x + w / 2, -0.12, z + d / 2, w, 0.24, d, p.paving, 1.3);
    }
    k.section?.("");
    for (const [x,z] of tactileLandings) {
        const inward = x === office.plots.square[0]+office.plots.square[2] ? -1 : 1;
        for (const offset of [.72,1.01]) for (let row=-6; row<=6; row++)
            k.put(cyl(.032,.039,.014,8),x+inward*offset,.006,z+row*.29,p.brass,floorFinish.metal);
    }
    const [cabX,cabZ] = office.cabinet;
    k.block(cabX+.635,.003,cabZ,.47,.008,.74,0x4d514c,.026,floorFinish.metal);
    k.block(cabX+.635,.008,cabZ,.44,.008,.71,0x958d79,.021,floorFinish.metal);
    for (const dx of [-.175,.175]) for (const dz of [-.285,.285])
        k.put(cyl(.013,.013,.004,8),cabX+.635+dx,.014,cabZ+dz,p.brass,floorFinish.metal);
    for (const offset of [-0.718, 0.718]) k.block(-22, -0.115, 9.45 + offset, 178, 0.08, 0.07, p.metal, 0, floorFinish.metal);
    if (!liveCrossings) studyCrossings(k);
    const [fx, fz] = office.fountain;
    if (originalFountain) {
        // The Records player places the original sculpture here. Keep its water and
        // the raised 12 mm meniscus in the street's existing water batch.
        const hole = .546, seam = .045;
        k.put(new T.RingGeometry(hole+seam,2.94,64).rotateX(-Math.PI/2),fx,.39,fz,p.water,{water:true});
        const profile = [[hole-.018,.402],[hole-.005,.396],[hole+.012,.3915],[hole+seam,.39]];
        const lip = new T.LatheGeometry(profile.map(([r,h])=>new T.Vector2(r,h)),64);
        const index=lip.index, normal=lip.attributes.normal;
        for (let i=0;i<index.count;i+=3) {
            const b=index.getX(i+1);
            index.setX(i+1,index.getX(i+2)); index.setX(i+2,b);
        }
        for(let i=0;i<normal.count;i++) normal.setXYZ(i,-normal.getX(i),-normal.getY(i),-normal.getZ(i));
        k.put(lip,fx,0,fz,p.water,{water:true});
        return;
    }
    k.put(cyl(3.61, 3.76, 0.45, 40), fx, 0.2, fz, p.cap, floorFinish.stone);
    k.put(cyl(3.28, 3.28, 0.08, 40), fx, 0.44, fz, p.water, { water: true });
    k.put(cyl(0.38, 0.92, 1.35), fx, 1.07, fz, p.shade);
    k.put(new T.SphereGeometry(0.58, 16, 10), fx, 2.2, fz, p.brass);
    k.put(new T.TorusGeometry(1.28, 0.083, 6, 40), fx, 2.15, fz, p.metal, { pitch: 0.42, roll: -0.52 });
}
function outerBuildings(k) {
    streetWall(k);
    for (const site of localTowers) {
        k.section?.(site.name.replaceAll(" ", "_"));
        tower(k, site, true);
    }
    k.section?.("");
    for (const zone of office.neighbourhood) {
        const parcel = parcels[zone.id];
        if (!parcel) continue;
        const [xx, zz] = zone.a,
            [x0, z0] = zone.b;
        const w = Math.min(45, (xx - x0) * 0.68),
            d = Math.min(40, (zz - z0) * 0.62);
        tower(k, { x: (xx + x0) / 2, z: (zz + z0) / 2, w, d, ...parcel });
    }
}
function flagships(k, originalLandmarks) {
    const far = { distant: true };
    for (const site of skylineSites) tower(k, site);
    tower(k, { kind: "disc", x: -189, z: -97, w: 29, d: 28, h: 107 });
    tower(k, { kind: "disc", x: 102, z: -168, w: 36, d: 35, h: 136 });
    if (originalLandmarks) return; // The Records player places the Unity models from these same addresses.
    for (const m of office.landmarks) {
        const [x, z] = m.at,
            h = m.height;
        if (m.mesh === "GateDisc" || m.mesh === "Skyport") {
            tower(k, { kind: "disc", x, z, w: 42, d: 42, h });
            continue;
        }
        if (m.mesh === "CrownTerminal") {
            tower(k, { kind: "spire", x, z, w: 91, d: 77, h: 360 });
        } else if (m.mesh === "Planetarium") {
            k.put(cyl(8, 23, h * 0.7, 20), x, h * 0.35, z, p.stone, far);
            k.put(new T.SphereGeometry(h * 0.18, 24, 12), x, h * 0.82, z, p.plaster, far);
        } else if (m.mesh === "AvenueArch") {
            k.put(new T.TorusGeometry(h * 0.48, 4.2, 8, 40), x, h * 0.5, z, p.plaster, far);
        } else if (m.mesh === "Skylon") k.put(cyl(0.34, 8, h, 12), x, h / 2, z, p.plaster, far);
    }
}
export function cityBuildings(k, originalLandmarks = false) {
    outerBuildings(k);
    flagships(k, originalLandmarks);
    outerQuays(k);
    k.section?.("Radiogram_House");
    radiogram(k);
    k.section?.("Sunset_Lido");
    lidoArchitecture(k);
    k.section?.("Zephyr_Hall");
    zephyrArchitecture(k);
    k.section?.("");
    quarterFrontages(k);
    quarterEdges(k);
}
export function buildDistrict(scene, separateRooms = false, { furnishedCafe = false, originalFountain = false, originalLandmarks = false, liveCrossings = false, encodeFinishes = false } = {}) {
    const k = batch(scene, separateRooms, encodeFinishes);
    streets(k, originalFountain, liveCrossings);
    raisedEntrances(k);
    rocketMarket(k);
    streetDining(k, furnishedCafe);
    frontages(k, undefined, furnishedCafe);
    lyricCinema(k);
    pneumaticPost(k);
    palmHouse(k);
    gardenPaving(k);
    cityBuildings(k, originalLandmarks);
    infrastructure(k);
    skytrainWorks(k);
    crownSquare(k);
    const setClay = k.finish();
    scene.background = new T.Color(0xc9d9e9);
    scene.fog = new T.FogExp2(0xcbd9e4, 0.00092);
    const skyDome = new T.Mesh(
        new T.SphereGeometry(1, 24, 12),
        new T.ShaderMaterial({
            side: T.BackSide,
            depthWrite: false,
            toneMapped: false,
            uniforms: { horizon: { value: new T.Color(0xe0e4e9) }, zenith: { value: new T.Color(0x81a9d1) } },
            vertexShader: `varying vec3 ray;
            void main(){ray=position;vec4 clip=projectionMatrix*vec4(mat3(viewMatrix)*position,1.0);gl_Position=clip.xyww;}`,
            fragmentShader: `uniform vec3 horizon; uniform vec3 zenith; varying vec3 ray;
            void main(){
                gl_FragColor=vec4(mix(horizon,zenith,smoothstep(-.04,.66,normalize(ray).y)),1.);
                #include <colorspace_fragment>
            }`,
        }),
    );
    skyDome.frustumCulled = false;
    skyDome.renderOrder = 1;
    scene.add(skyDome);
    const sky = new T.HemisphereLight(0xeaf3ff, 0xd4c0a8, 2.0);
    const sun = new T.DirectionalLight(0xffe7ca, 2.65);
    sun.position.set(54, 126, 50);
    sun.target.position.set(-5, 0, -19);
    sun.castShadow = true;
    sun.shadow.mapSize.set(2048, 2048);
    Object.assign(sun.shadow.camera, { left: -99, right: 99, top: 85, bottom: -85, near: 2, far: 252 });
    sun.shadow.normalBias = 0.045;
    sun.shadow.bias = -0.00023;
    scene.add(sky, sun, sun.target);
    function lightAt(x, z) {
        if (Math.hypot(x - sun.target.position.x, z - sun.target.position.z) < 57) return false;
        const cx = Math.round(x / 48) * 48,
            cz = Math.round(z / 48) * 48;
        sun.target.position.set(cx, 0, cz);
        sun.position.set(cx + 59, 126, cz + 69);
        return true;
    }
    return { setClay, lightAt };
}
