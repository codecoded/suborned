import * as T from "three";
import { facadeMaterial } from "./facade.js";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";

export const paint = {
    plaster: 0xe5e0d2,
    cap: 0xf4eddd,
    shade: 0xa1a69d,
    recess: 0x586766,
    paving: 0xc7c4b9,
    road: 0x626b6b,
    water: 0x739998,
    metal: 0xb4bbab,
    brass: 0xb99966,
    gallery: 0x839f97,
    upper: 0xba9380,
    stone: 0xcfcfc4,
};
export function roundBlock(w, h, d, r = 0.7) {
    r = Math.min(r, w / 2 - 0.002, d / 2 - 0.002);
    if (r < 0.02) return new T.BoxGeometry(w, h, d);
    const a = w / 2,
        b = d / 2;
    const s = new T.Shape();
    s.moveTo(-a + r, -b);
    s.lineTo(a - r, -b);
    s.quadraticCurveTo(a, -b, a, -b + r);
    s.lineTo(a, b - r);
    s.quadraticCurveTo(a, b, a - r, b);
    s.lineTo(-a + r, b);
    s.quadraticCurveTo(-a, b, -a, b - r);
    s.lineTo(-a, -b + r);
    s.quadraticCurveTo(-a, -b, -a + r, -b);
    return new T.ExtrudeGeometry(s, { depth: h, bevelEnabled: false, curveSegments: 5 })
        .rotateX(-Math.PI / 2)
        .translate(0, -h / 2, 0);
}
export const cyl = (r, base, h, seg = 24) => new T.CylinderGeometry(r, base, h, seg);
export const hoop = (r, t, seg = 36) => new T.TorusGeometry(r, t, 6, seg).rotateX(Math.PI / 2);
export function sleeve(r, h, start = 0.68, span = Math.PI * 2 - 1.36) {
    return new T.CylinderGeometry(r, r, h, 32, 1, true, start, span);
}
export function glass() {
    const m = new T.MeshPhongMaterial({
        color: 0xaacdc5,
        specular: 0xffffff,
        shininess: 75,
        transparent: true,
        opacity: 1,
        depthWrite: false,
    });
    m.onBeforeCompile = (s) => {
        s.fragmentShader = s.fragmentShader.replace(
            "#include <opaque_fragment>",
            "float rim = pow(1.0 - abs(dot(normal, normalize(vViewPosition))), 2.1);\nvec3 exterior = inverseTransformDirection(normal, viewMatrix);\nfloat glint = pow(max(0.0, dot(exterior, normalize(vec3(0.62,0.12,0.76)))), 34.0);\noutgoingLight = mix(vec3(.15,.42,.43),vec3(.90,.97,.94), min(1.0,.75*rim+.90*glint));\ndiffuseColor.a *= .15+.43*rim+.27*glint;\n#include <opaque_fragment>",
        );
    };
    return m;
}
export function batch(scene) {
    const bins = new Map(),
        v = new T.Vector3(),
        quat = new T.Quaternion(),
        matrix = new T.Matrix4(),
        euler = new T.Euler(),
        color = new T.Color(),
        unit = new T.Vector3(1, 1, 1);
    const solid = new T.MeshStandardMaterial({ vertexColors: true, roughness: 0.72, metalness: 0.08 });
    const glazing = glass();
    const facades = facadeMaterial();
    function put(g, x, y, z, c, options = {}) {
        const type = options.glass ? "glass" : options.tower ? "tower" : options.distant ? "distant" : "solid";
        const sector = type === "distant" ? 320 : type === "tower" ? 96 : 38;
        const id = [type, Math.floor(x / sector), Math.floor(z / sector)].join("/");
        let bin = bins.get(id);
        if (!bin) {
            bin = { type, items: [] };
            bins.set(id, bin);
        }
        const geo = g.index ? g.toNonIndexed() : g;
        if (geo !== g) g.dispose();
        if (type === "tower" || type === "distant") {
            if (!options.floors) {
                const uv = new Float32Array(geo.attributes.position.count * 2);
                uv.fill(0.06);
                geo.setAttribute("uv", new T.BufferAttribute(uv, 2));
            }
        } else geo.deleteAttribute("uv");
        matrix.compose(
            v.set(x, y, z),
            quat.setFromEuler(euler.set(options.pitch || 0, options.yaw || 0, options.roll || 0)),
            options.scale || unit,
        );
        geo.applyMatrix4(matrix);
        if (type !== "glass") {
            const rgb = new Float32Array(geo.attributes.position.count * 3);
            color.set(c);
            for (let i = 0; i < rgb.length; i += 3) {
                rgb[i] = color.r;
                rgb[i + 1] = color.g;
                rgb[i + 2] = color.b;
            }
            geo.setAttribute("color", new T.BufferAttribute(rgb, 3));
        }
        bin.items.push(geo);
    }
    function block(x, y, z, w, h, d, c, r = 0, opt) {
        put(roundBlock(w, h, d, r), x, y, z, c, opt);
    }
    function rod(a, b, r, c, opt) {
        const from = new T.Vector3(...a),
            end = new T.Vector3(...b),
            dir = end.clone().sub(from);
        const g = cyl(r, r, dir.length(), 8);
        g.applyQuaternion(new T.Quaternion().setFromUnitVectors(new T.Vector3(0, 1, 0), dir.normalize()));
        const mid = from.lerp(end, 0.5);
        put(g, mid.x, mid.y, mid.z, c, opt);
    }
    function finish() {
        const opaque = [];
        const clay = new T.MeshStandardMaterial({ color: 0xd8d1c2, roughness: 0.91 });
        for (const { items, type } of bins.values()) {
            const geo = mergeGeometries(items);
            if (!geo) throw Error("Incompatible architectural geometry");
            for (const g of items) g.dispose();
            geo.computeBoundingSphere();
            const mesh = new T.Mesh(geo, type === "glass" ? glazing : type === "solid" ? solid : facades);
            mesh.castShadow = type === "solid" || type === "tower";
            mesh.receiveShadow = mesh.castShadow;
            mesh.matrixAutoUpdate = false;
            if (type === "glass") mesh.renderOrder = 2;
            scene.add(mesh);
            if (type !== "glass") opaque.push([mesh, mesh.material]);
        }
        bins.clear();
        return (enabled) => {
            for (const [mesh, original] of opaque) mesh.material = enabled ? clay : original;
        };
    }
    return { put, block, rod, finish };
}
