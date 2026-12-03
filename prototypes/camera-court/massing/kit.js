import { footing, groundSurvey } from "./ground-footing.js";
import { pierStockUV } from "./pier-shoe.js";
import * as T from "three";
import { promenadeFinish, brushedAlloy } from "./quarter-materials.js";
import { transitFinish, trimUV } from "./transit-trim.js";
import { facadeMaterial } from "./facade.js";
import { architecturalFinish, finish as stock } from "./architectural-finishes.js";
import { timberBoard } from "./surface-uv.js";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";

export const paint = {
    plaster: 0xefdec6,
    cap: 0xffefda,
    stone: 0xdeceb9,
    shade: 0xa89f98,
    recess: 0x555e65,
    glazing: 0x5a8090,
    paving: 0xd1c1b6,
    road: 0x59616b,
    water: 0x6da8af,
    metal: 0xbccbd0,
    brass: 0xc69a66,
    gallery: 0x53928e,
    upper: 0xc18a73,
    dining: 0xdfa775,
};
// The floor-detail material reads this constant per face. All finishes in a
// sector share a draw, including the small metal inlays and boarding plates.
export const floorFinish = Object.fromEntries(
    ["ground", "planting", "coping", "mosaic", "metal", "stone", "boarding", "linoleum", "poolBorder"].map((name, floorDetail) =>
        [name, { floorDetail }]),
);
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
export function glass(perPaneTint = false) {
    const m = new T.MeshPhongMaterial({
        color: 0xaacdc5,
        vertexColors: perPaneTint,
        specular: 0xffffff,
        shininess: 75,
        transparent: true,
        opacity: 1,
        depthWrite: false,
    });
    m.onBeforeCompile = (s) => {
        s.fragmentShader = s.fragmentShader.replace(
            "#include <opaque_fragment>",
            `float rim = pow(1.0 - abs(dot(normal, normalize(vViewPosition))), 2.1);
            vec3 exterior = inverseTransformDirection(normal, viewMatrix);
            float glint = pow(max(0.0, dot(exterior, normalize(vec3(.62,.12,.76)))), 34.0);
            #ifdef USE_COLOR
                float smoke = 1.0 - vColor.r;
                vec3 pane = mix(vec3(.15,.42,.43),vec3(.026,.118,.15),smoke);
                float tint = .15 + smoke * .40 * (1. - rim);
            #else
                vec3 pane = vec3(.31,.33,.34);
                float tint = .072;
            #endif
            outgoingLight = mix(pane,vec3(.90,.97,.94), min(1.0,.75*rim+.90*glint));
            diffuseColor.a *= tint+.43*rim+.27*glint;
            #include <opaque_fragment>`,
        );
    };
    return m;
}
// Local street windows reflect a strip of sky as the camera turns. They
// stay opaque for depth testing and share one finish across the precinct.
function streetGlazing() {
    const material = new T.MeshStandardMaterial({ vertexColors: true, roughness: 0.32, metalness: 0.12 });
    material.onBeforeCompile = (shader) => {
        shader.fragmentShader = shader.fragmentShader.replace(
            "#include <opaque_fragment>",
            `
            vec3 eye = normalize(vViewPosition);
            vec3 reflected = inverseTransformDirection(reflect(-eye, normal), viewMatrix);
            float sky = smoothstep(-.22, .38, reflected.y);
            float edge = pow(1. - clamp(dot(normal, eye), 0., 1.), 3.);
            outgoingLight += mix(vec3(.027,.035,.037), vec3(.18,.26,.34), sky) * (.20 + .58 * edge);
            #include <opaque_fragment>`,
        );
    };
    return material;
}
export function batch(scene, separateRooms = false, encodeFinishes = false) {
    let room = "", terrainSection = "";
    const survey = groundSurvey();
    const bins = new Map(),
        v = new T.Vector3(),
        quat = new T.Quaternion(),
        matrix = new T.Matrix4(),
        euler = new T.Euler(),
        color = new T.Color(),
        unit = new T.Vector3(1, 1, 1);
    const solid = new T.MeshStandardMaterial({ vertexColors: true, roughness: 0.72, metalness: 0.08 });
    const glazing = glass(true);
    const facades = facadeMaterial();
    const materials = {
        glass: glazing,
        amberglass: new T.MeshStandardMaterial({vertexColors:true,transparent:true,opacity:.54,metalness:.18,roughness:.19,side:T.DoubleSide,depthWrite:false}),
        liftglass: glass(),
        hardware: transitFinish(),
        solid,
        walnut: solid,
        floorwork: solid,
        viaduct: solid,
        pavers: promenadeFinish(),
        water: new T.MeshStandardMaterial({ vertexColors: true, roughness: .16, metalness: .03 }),
        opal: new T.MeshBasicMaterial({ vertexColors: true }),
        arcade: streetGlazing(),
        alloy: brushedAlloy(),
        window: streetGlazing(),
        tower: facades,
        distant: facades,
    };
    const skyTint = new T.Color(0xb3ccd1),
        sillTint = new T.Color(0x6e7771),
        head = new T.Color(),
        sill = new T.Color();
    function put(g, x, y, z, c, options = {}) {
        const type = options.amberglass ? "amberglass" : options.floorDetail !== undefined ? "floorwork" : options.walnut ? "walnut" : options.trim !== undefined ? "hardware" : options.glass === "lift" ? "liftglass" : options.opal ? "opal" : options.arcade ? "arcade" : options.water ? "water" : options.glass
            ? "glass"
            : options.alloy
              ? "alloy"
              : options.pavers
                ? "pavers"
                : options.window && !(encodeFinishes && options.unbrokenPane)
                  ? "window"
                  : options.tower
                    ? "tower"
                    : options.viaduct
                      ? "viaduct"
                      : options.distant
                        ? "distant"
                        : "solid";
        // Fittings ride in the existing opaque sector draw. Plain triangles in that
        // sector take a sentinel UV and keep their original vertex-painted finish.
        const binType = type === "hardware" ? "solid" : type;
        const sector = type === "distant" ? 320 : type === "viaduct" ? 112 : type === "tower" ? 96 : 38;
        const id = [binType, room || "city", Math.floor(x / sector), Math.floor(z / sector)].join("__");
        let bin = bins.get(id);
        if (!bin) {
            bin = { type: binType, items: [], hasTrim: false };
            bins.set(id, bin);
        }
        const geo = g.index ? g.toNonIndexed() : g;
        if (encodeFinishes) {
            const [finish, pigment] = architecturalFinish(paint, c, type, g, room, options.surface);
            c = pigment;
            geo.setAttribute("finish", new T.BufferAttribute(new Uint8Array(geo.attributes.position.count).fill(finish), 1));
        }
        if (geo !== g) g.dispose();
        if (type === "tower" || type === "distant") {
            if (options.floors) {
                const uv = geo.attributes.uv;
                // Store the bay's use in the sign of the packed coordinates.
                // The shell's arclength and floor scale survive sector merging.
                const dwelling = encodeFinishes && type === "tower" && options.bayUse === "dwelling";
                const service = encodeFinishes && type === "tower" && options.bayUse === "service";
                for (let i = 0; i < uv.count; i++) {
                    const u = uv.getX(i) / 4, v = uv.getY(i) / 2;
                    uv.setXY(i, dwelling ? -1 - u : u, service ? -1 - v : v);
                }
            } else if (options.unbrokenPane) {
                // Centre of a clear, undivided bay on the architectural sheet.
                // Its reflected view still turns across a curved clerestory.
                const uv = geo.attributes.uv;
                for (let i = 0; i < uv.count; i++) uv.setXY(i,1.36/4,.57/2);
            } else {
                const uv = new Float32Array(geo.attributes.position.count * 2);
                uv.fill(0.015);
                geo.setAttribute("uv", new T.BufferAttribute(uv, 2));
            }
        } else if (type === "floorwork") {
            const finish = new Float32Array(geo.attributes.position.count * 2);
            const border = options.floorDetail === floorFinish.poolBorder.floorDetail;
            for (let i = 0; i < geo.attributes.position.count; i++) {
                finish[i*2] = options.floorDetail + (border ? .25*geo.attributes.uv.getY(i) : 0);
                finish[i*2+1] = options.course || border ? geo.attributes.uv.getX(i) : geo.attributes.position.getZ(i);
            }
            geo.setAttribute("uv", new T.BufferAttribute(finish, 2));
        } else if (type === "hardware") {
            trimUV(geo, options);
            bin.hasTrim = true;
        } else if (type === "liftglass") {
            const uv = geo.attributes.uv;
            for (let i = 0; i < uv.count; i++)
                uv.setXY(i, options.arcStart + uv.getX(i) * options.arcSpan,
                    options.glassBase + uv.getY(i) * options.glassHeight);
        } else if (type === "opal") {
            // Keep fitted optics and existing sign / pavement lenses in the same sector batch.
            if (!options.fixture) geo.setAttribute("uv", new T.BufferAttribute(new Float32Array(geo.attributes.position.count*2),2));
        } else if (type === "pavers") {
            if (!options.stair) geo.setAttribute("uv",new T.BufferAttribute(new Float32Array(geo.attributes.position.count*2),2));
        } else if (encodeFinishes && options.pierStock) {
            pierStockUV(geo, options.pierStock);
        } else if (encodeFinishes && options.footing) {
            // Footing vertices already carry the baked contact weight in UV.
        } else if (encodeFinishes && options.surfaceUV) {
            // Negative V distinguishes measured surface UVs from rail hardware in a shared sector.
            const uv = geo.attributes.uv;
            for (let i = 0; i < uv.count; i++) uv.setY(i, -2 - uv.getY(i));
        } else if (type !== "walnut") geo.deleteAttribute("uv");
        matrix.compose(
            v.set(x, y, z),
            quat.setFromEuler(euler.set(options.pitch || 0, options.yaw || 0, options.roll || 0)),
            options.scale || unit,
        );
        geo.applyMatrix4(matrix);
        if (terrainSection === "sidewalk" || terrainSection === "carriageway") survey.record(geo);
        const pos = geo.attributes.position,
            rgb = new Float32Array(pos.count * 3);
        // Clear lift panels and smoked passenger windows can share a batch.
        color.set(type === "liftglass" ? 0xffffff : type === "glass" ? (options.glass === "smoked" ? 0x54838b : 0xffffff) : c);
        if (type === "window") {
            geo.computeBoundingBox();
            sill.copy(color).lerp(sillTint, 0.33);
            head.copy(color).lerp(skyTint, 0.57);
        }
        for (let i = 0; i < pos.count; i++) {
            if (type === "window") {
                const { min, max } = geo.boundingBox;
                color.lerpColors(sill, head, T.MathUtils.inverseLerp(min.y, max.y, pos.getY(i)));
            }
            color.toArray(rgb, i * 3);
        }
        geo.setAttribute("color", new T.BufferAttribute(rgb, 3));
        bin.items.push(geo);
    }
    function block(x, y, z, w, h, d, c, r = 0, opt) {
        const mesh=roundBlock(w, h, d, r);
        if (encodeFinishes && opt?.surface===stock.walnut) {
            timberBoard(mesh,[w,h,d],x,z);
            opt={...opt,surfaceUV:true};
        }
        put(mesh, x, y, z, c, opt);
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
        for (const [id, { items, type, hasTrim }] of bins) {
            if (hasTrim || (["solid","viaduct"].includes(type) && items.some(item => item.hasAttribute("uv")))) {
                for (const part of items) {
                    if (part.attributes.uv) continue;
                    const sentinel = new Float32Array(part.attributes.position.count * 2).fill(-1);
                    part.setAttribute("uv", new T.BufferAttribute(sentinel, 2));
                }
            }
            const geo = mergeGeometries(items);
            if (!geo) throw Error("Incompatible architectural geometry");
            for (const g of items) g.dispose();
            geo.computeBoundingSphere();
            const mesh = new T.Mesh(geo, hasTrim ? materials.hardware : materials[type]);
            mesh.name = hasTrim ? id.replace(/^solid__/, "hardware__") : id;
            const transparent = type === "glass" || type === "liftglass" || type === "amberglass";
            mesh.castShadow = !transparent && type !== "distant";
            mesh.receiveShadow = mesh.castShadow;
            mesh.matrixAutoUpdate = false;
            if (transparent) mesh.renderOrder = 2;
            scene.add(mesh);
            if (!transparent) opaque.push([mesh, mesh.material]);
        }
        bins.clear();
        return (enabled) => {
            for (const [mesh, original] of opaque) mesh.material = enabled ? clay : original;
        };
    }
    function railwaySection(geometry, x, y, z, id, tier) {
        const mesh = new T.Mesh(geometry, solid);
        mesh.name = [["railnear","railmid","railfar"][tier], room || "city", id].join("__");
        mesh.position.set(x,y,z);
        mesh.castShadow = mesh.receiveShadow = true;
        scene.add(mesh);
    }
    return { put, block, rod, finish, railwaySection, nativeRailLods:encodeFinishes,
        grade: survey.heightAt,
        seat(x,z,outline,top,options) { footing(put,survey.heightAt,x,z,outline,top,options); },
        section(name) { terrainSection=name; if (separateRooms) room=name; } };
}
