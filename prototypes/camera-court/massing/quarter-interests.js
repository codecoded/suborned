import * as T from "three";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";
import { saloonLamps } from "./atomic-ferry.js";
import { paving } from "./quarter-kit.js";
import { quarters, broadcast, tidal, zephyr, pools } from "./three-districts.js";

const stand = (d) => d.where([d.mark.at[0] + 0.9, d.mark.at[1] + 0.25]);
export const attendants = quarters.map((d) => {
    const { x, z } = stand(d);
    return {
        x,
        z,
        y: 0,
        d: 0,
        speed: 0,
        phase: 0,
        level: 0,
        heading: -2,
        scale: 1.01,
        route: {
            sample(_, p) {
                Object.assign(p, { x, z, heading: -2 });
            },
        },
    };
});
export function districtInterests(scene) {
    function prop(d, g, m, x, y, z) {
        const o = new T.Mesh(g, m);
        o.position.set(d.origin[0] + x, y, d.origin[1] + z);
        scene.add(o);
        return o;
    }
    const enamel = new T.MeshStandardMaterial({ color: 0x426d67, roughness: 0.52 }),
        brass = new T.MeshStandardMaterial({ color: 0xdbb16f, metalness: 0.32, roughness: 0.37 }),
        porcelain = new T.MeshStandardMaterial({ color: 0xf8e6c1 });
    // One illuminated gauge is large enough to read from the listening court.
    const front = -15.33;
    prop(broadcast, new T.BoxGeometry(7.7, 2.72, 0.22), enamel, 0, 3.38, front);
    const gauge = prop(broadcast, new T.CircleGeometry(1.12, 24, 0, Math.PI), porcelain, 0, 3.05, front + 0.12);
    const ticks = [];
    for (let i = 0; i < 9; i++) {
        const a = ((i + 0.48) * Math.PI) / 9;
        ticks.push(
            new T.BoxGeometry(0.05, 0.17, 0.025)
                .rotateZ(a - Math.PI / 2)
                .translate(0.91 * Math.cos(a), 0.91 * Math.sin(a), 0),
        );
    }
    prop(broadcast, mergeGeometries(ticks), brass, 0, 3.05, front + 0.16);
    ticks.forEach((g) => g.dispose());
    const needle = prop(
        broadcast,
        new T.BoxGeometry(0.91, 0.06, 0.037).translate(0.45, 0, 0),
        enamel,
        0,
        3.05,
        gauge.position.z - broadcast.origin[1] + 0.09,
    );

    const water = new T.MeshStandardMaterial({ color: 0x3b9b9a, roughness: 0.24, metalness: 0.18 });
    const time = { value: 0 };
    water.onBeforeCompile = (s) => {
        s.uniforms.tideClock = time;
        s.vertexShader =
            "varying vec2 waterXZ;\n" +
            s.vertexShader.replace("#include <begin_vertex>", "#include <begin_vertex>\n waterXZ=position.xz;");
        s.fragmentShader =
            "varying vec2 waterXZ;uniform float tideClock;\n" +
            s.fragmentShader.replace(
                "#include <color_fragment>",
                `#include <color_fragment>
        vec2 w=waterXZ;
        float t=tideClock;
        float u=sin(w.x*2.21+w.y*1.1+.81*sin(w.y*1.58+w.x*.41-t*.47)+.28*sin(w.x*2.8+w.y*1.7+t*.36)+t*.67);
        float v=sin(-w.x*.74+w.y*3.65+.67*sin(w.x*1.64+w.y*.54+t*.38)-t*.72);
        float filament=min(abs(u+.28*v),abs(v-.39*u));
        float lace=(1.-smoothstep(.045,.21+fwidth(filament)*.45,filament))*(.5+.5*sin(w.y*.47-w.x*.29+t*.27));
        float depth=min(length((w-vec2(-5.,-1.))/vec2(12.8,8.2)),length((w-vec2(8.,15.2))/vec2(6.6,4.05)));
        diffuseColor.rgb=mix(vec3(.035,.29,.31),vec3(.17,.54,.48),smoothstep(.39,1.02,depth));
        diffuseColor.rgb+=vec3(.23,.30,.24)*lace+vec3(.013)*u;`,
            );
    };
    const surfaces = pools.map((p) => paving(p));
    prop(tidal, mergeGeometries(surfaces), water, 0, -0.17, 0).name = "water__city__lido";
    surfaces.forEach((g) => g.dispose());
    const jets = [];
    for (const [x, z] of [
        [-12, -6],
        [-8, -8],
        [-4, -8.9],
    ]) {
        const path = new T.QuadraticBezierCurve3(
            new T.Vector3(x, 0, z),
            new T.Vector3(x + 0.6, 5.9, z + 2),
            new T.Vector3(x + 1.7, -0.15, z + 4.5),
        );
        jets.push(new T.TubeGeometry(path, 13, 0.072, 6, false));
    }
    const fountain = prop(
        tidal,
        mergeGeometries(jets),
        new T.MeshStandardMaterial({ color: 0xa1e4d7, roughness: 0.19 }),
        0,
        0,
        0,
    );
    jets.forEach((g) => g.dispose());
    const lamps = new T.InstancedMesh(
        new T.SphereGeometry(1, 10, 6).scale(0.19, 0.12, 0.65),
        new T.MeshBasicMaterial({ toneMapped: false }),
        saloonLamps.length,
    );
    lamps.position.set(zephyr.origin[0], 0, zephyr.origin[1]);
    const dim = new T.Color(0x83715f),
        lit = new T.Color(0xffe39e),
        lampColor = new T.Color();
    saloonLamps.forEach(([x, y, z], i) => {
        lamps.setMatrixAt(i, new T.Matrix4().makeTranslation(x, y, z));
        lamps.setColorAt(i, dim);
    });
    scene.add(lamps);
    let saloonLit = false,
        lampsOn = 0;
    const active = new Map();
    const nearby = (a) =>
        a.ride || a.trainTrip || a.level !== 0
            ? null
            : quarters.find((d) => {
                  const p = stand(d);
                  return Math.hypot(a.x - p.x, a.z - p.z) < 3.5;
              });
    function speak(agent) {
        const q = nearby(agent);
        if (!q) return "";
        if (q === zephyr) {
            saloonLit = !saloonLit;
            return saloonLit ? q.mark.reply : q.mark.dimReply;
        }
        active.set(q.id, 14);
        return q.mark.reply;
    }
    function step(dt) {
        time.value += dt;
        for (const [id, t] of active) {
            if (t <= dt) active.delete(id);
            else active.set(id, t - dt);
        }
        needle.rotation.z = active.has("radio") ? 0.32 + 0.44 * (1 + Math.sin(time.value * 6.8)) : 2.79;
        const target = active.has("lido") ? 1 : 0;
        fountain.scale.y = T.MathUtils.damp(fountain.scale.y, target, 5, dt);
        fountain.visible = fountain.scale.y > 0.025;
        const rows = saloonLamps.length / 2;
        const next = T.MathUtils.clamp(lampsOn + (saloonLit ? 1 : -1) * dt * 6, 0, rows);
        if (next !== lampsOn) {
            for (let i = 0; i < lamps.count; i++) {
                const shine = T.MathUtils.clamp(next - Math.floor(i / 2), 0, 1);
                lamps.setColorAt(i, lampColor.copy(dim).lerp(lit, shine));
            }
            lamps.instanceColor.needsUpdate = true;
            lampsOn = next;
        }
    }
    fountain.scale.y = 0;
    step(0);
    return {
        prompt(a) {
            const d = nearby(a);
            return d === zephyr && saloonLit ? d.mark.dimVerb : d?.mark.verb || "";
        },
        speak,
        step,
        active: () => (saloonLit ? [...active.keys(), zephyr.id] : [...active.keys()]),
    };
}
