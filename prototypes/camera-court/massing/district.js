import * as T from "three";
import { office, civic, masses } from "./plan.js";
import { batch, paint as p, cyl, hoop } from "./kit.js";
import { localTowers, parcelHeights, skylineSites } from "./tower-sites.js";
import { tower } from "./towers.js";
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
function frontages(k) {
    for (const {
        id,
        rect: [left, top, w, d],
        h,
    } of masses) {
        const x = left + w / 2,
            z = top + d / 2,
            r = Math.min(1.75, w * 0.21, d * 0.21);
        if (id === "clock_hall") {
            k.block(x, 11.45, z, w, 22.9, d, p.plaster, r);
            k.block(x, 26.28, z, w + 0.6, 0.67, d + 0.6, p.cap, r);
            for (const side of [-1, 1]) k.block(x + side * (w / 2 - 0.8), 24.55, z, 1.6, 3.4, d, p.stone, 0.4);
            k.put(cyl(1.25, 1.65, 5.4, 20), x, 29.3, z, p.stone);
            k.put(new T.TorusGeometry(1.9, 0.22, 8, 32), x, 33.2, z, p.brass);
            continue;
        }
        if (id === "records_wing") {
            k.block(x, h * 0.38, z, w, h * 0.76, d, p.plaster, 0.8);
            k.block(x, h * 0.82, z, w * 0.79, h * 0.12, d * 0.8, p.shade, 0.65);
            k.block(x, h * 0.93, z, w * 0.54, h * 0.16, d * 0.59, p.plaster, 0.45);
            continue;
        }
        const cafe = id.startsWith("cafe"),
            low = h < 6;
        k.block(x, 1.6, z, w, 3.2, d, low ? p.recess : p.shade, r);
        if (h > 3.6) k.block(x, (h + 3.2) / 2, z, w, h - 3.2, d, p.plaster, r);
        k.block(x, 3.17, z, w + 0.35, 0.26, d + 0.35, p.cap, r + 0.15);
        if (!low) {
            const apron = id === "records" ? 1.9 : 0.45;
            k.block(x, 4.75, z, w + apron, 0.38, d + apron, p.cap, r + 0.24);
            if (h > 10) k.block(x, h - 1.55, z, w + 0.05, 0.66, d + 0.05, p.recess, r);
        }
        k.block(x, h - 0.13, z, w + 0.3, 0.32, d + 0.3, cafe ? p.gallery : p.cap, r + 0.06);
    }
}
function outerBuildings(k) {
    // Keep the tram frontages below the overhead line. Occupied towers rise
    // from the next row of lots, with a view north-west through Fountain Court.
    const near = [
        [-73, -55, 31, 10, 13],
        [-46, -55, 17, 10, 17],
        [-76, -78, 19, 23, 21],
        [43, -31, 16, 32, 29],
        [64, -59, 22, 20, 43],
        [51, 1, 25, 8, 9],
        [-107, -8, 9, 15, 15],
        [-128, 2, 17, 14, 22],
        [-75, 25, 18, 10, 11],
        [-48, 24, 26, 10, 12],
        [-12, 25, 24, 10, 16],
        [17, 26, 18, 12, 12],
    ];
    function terraced(x, z, w, d, h, opt) {
        const r = Math.min(w, d) * 0.18;
        k.block(x, h * 0.21, z, w, h * 0.42, d, p.stone, r, opt);
        k.block(x, h * 0.43, z, w + 1.2, 0.65, d + 1.2, p.cap, r, opt);
        k.block(x, h * 0.68, z, w * 0.79, h * 0.49, d * 0.83, p.plaster, r, opt);
        k.block(x, h * 0.91, z, w * 0.82, 0.64, d * 0.86, p.cap, r, opt);
        k.block(x, h * 0.96, z, w * 0.57, h * 0.08, d * 0.65, p.shade, r * 0.65, opt);
    }
    near.forEach((row) => terraced(...row));
    for (const site of localTowers) tower(k, site, true);
    for (const zone of office.neighbourhood) {
        const h = parcelHeights[zone.id];
        if (!h) continue;
        const [xx, zz] = zone.a,
            [x0, z0] = zone.b;
        const w = Math.min(45, (xx - x0) * 0.68),
            d = Math.min(40, (zz - z0) * 0.62);
        const kind = zone.use === "commercial" ? "spire" : "terrace";
        tower(k, { x: (xx + x0) / 2, z: (zz + z0) / 2, w, d, h, kind });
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
    k.finish();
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
}
