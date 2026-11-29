import * as T from "three";
import { office, civic } from "./plan.js";
import { batch, paint as p, cyl } from "./kit.js";
import { localTowers, parcels, skylineSites } from "./tower-sites.js";
import { tower } from "./towers.js";
import { frontages } from "./street-buildings.js";
import { streetWall } from "./neighbour-buildings.js";
import { infrastructure } from "./decks.js";

function streets(k) {
    k.block(-140, -0.79, -100, 2850, 0.6, 2750, p.shade, 0, { distant: true });
    for (const road of office.roads) {
        for (let i = 1; i < road.path.length; i++) {
            const [x, z] = road.path[i - 1],
                [xx, zz] = road.path[i];
            const len = Math.hypot(xx - x, zz - z),
                yaw = Math.atan2(xx - x, zz - z);
            k.block((x + xx) / 2, -0.28, (z + zz) / 2, road.width, 0.26, len + road.width * 0.5, p.road, 0, { yaw });
        }
    }
    for (const plot of Object.values(office.plots)) {
        const [x, z, w, d] = plot;
        k.block(x + w / 2, -0.12, z + d / 2, w, 0.24, d, p.paving, 1.3);
    }
    for (const c of civic.crossings.filter((g) => g.road === "orbit-walk")) {
        for (const s of [-1, 1]) {
            for (let t = -5; t <= 5; t += 2)
                k.block(c.at[0] + t, -0.138, c.at[1] + s * (c.width / 2 - 0.13), 0.3, 0.02, 0.14, p.cap, 0.04);
        }
    }
    for (const offset of [-0.718, 0.718]) k.block(-22, -0.115, 9.45 + offset, 178, 0.08, 0.07, p.metal);
    const [fx, fz] = office.fountain;
    k.put(cyl(3.61, 3.76, 0.45, 40), fx, 0.2, fz, p.cap);
    k.put(cyl(3.28, 3.28, 0.08, 40), fx, 0.44, fz, p.water);
    k.put(cyl(0.38, 0.92, 1.35), fx, 1.07, fz, p.shade);
    k.put(new T.SphereGeometry(0.58, 16, 10), fx, 2.2, fz, p.brass);
    k.put(new T.TorusGeometry(1.28, 0.083, 6, 40), fx, 2.15, fz, p.metal, { pitch: 0.42, roll: -0.52 });
    // The light rail sits behind the north street wall, with gaps under the piers.
    k.block(-22, 33, -58, 285, 1.05, 2.7, p.plaster);
    k.block(-22, 32.31, -58, 285, 0.42, 1.0, p.recess);
    for (const x of [-146, -105, -65, -24, 17, 57, 100]) {
        k.put(cyl(0.67, 1.17, 30, 12), x, 15, -58, p.stone);
        k.rod([x, 28, -58], [x - 4, 32.35, -58], 0.63, p.stone);
        k.rod([x, 28, -58], [x + 4, 32.35, -58], 0.63, p.stone);
    }
}
function outerBuildings(k) {
    streetWall(k);
    for (const site of localTowers) tower(k, site, true);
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
function flagships(k) {
    const far = { distant: true };
    for (const site of skylineSites) tower(k, site);
    tower(k, { kind: "disc", x: -189, z: -97, w: 29, d: 28, h: 107 });
    tower(k, { kind: "disc", x: 102, z: -168, w: 36, d: 35, h: 136 });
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
export function buildDistrict(scene) {
    const k = batch(scene);
    streets(k);
    frontages(k);
    outerBuildings(k);
    flagships(k);
    infrastructure(k);
    const setClay = k.finish();
    scene.background = new T.Color(0xc4d7e0);
    scene.fog = new T.FogExp2(0xcad8dc, 0.00092);
    const skyDome = new T.Mesh(
        new T.SphereGeometry(1, 24, 12),
        new T.ShaderMaterial({
            side: T.BackSide,
            depthWrite: false,
            toneMapped: false,
            uniforms: { horizon: { value: new T.Color(0xd3dddc) }, zenith: { value: new T.Color(0x91b4d1) } },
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
    const sky = new T.HemisphereLight(0xfff5df, 0x8d9c9c, 1.85);
    const sun = new T.DirectionalLight(0xffe6bd, 2.5);
    sun.position.set(-94, 109, 48);
    sun.target.position.set(-38, 0, -19);
    sun.castShadow = true;
    sun.shadow.mapSize.set(2048, 2048);
    Object.assign(sun.shadow.camera, { left: -89, right: 89, top: 77, bottom: -77, near: 2, far: 252 });
    sun.shadow.normalBias = 0.045;
    sun.shadow.bias = -0.00023;
    scene.add(sky, sun, sun.target);
    return { setClay };
}
