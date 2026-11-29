import * as T from "three";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";
import { footprint, levels, lifts, tramDeck, skyDeck, bakeWalks } from "./streets.js";

const TAU = Math.PI * 2;
export function district(scene, library, visibility) {
    const { meshes, images } = library,
        bins = new Map(),
        picks = [],
        streetProps = [],
        traffic = [];
    const transform = new T.Object3D(),
        cube = new T.BoxGeometry(1, 1, 1),
        paving = new T.PlaneGeometry(1, 1).rotateX(-Math.PI / 2);
    let owner = null;
    function building(name, draw, deckHeight = null) {
        const previous = owner;
        owner = visibility.create(name, deckHeight);
        const result = draw();
        owner = previous;
        return result;
    }
    const rod = new T.CylinderGeometry(0.5, 0.5, 1, 10),
        sphere = new T.SphereGeometry(0.5, 12, 8);
    const paint = new T.MeshLambertMaterial({ vertexColors: true });
    const ceramic = new T.MeshLambertMaterial({ map: images.stone, vertexColors: true });
    const shop = new T.MeshLambertMaterial({ map: images.lantern, vertexColors: true, side: T.DoubleSide });
    const produce = new T.MeshLambertMaterial({ map: images.market, vertexColors: true, side: T.DoubleSide });
    const farMat = new T.MeshLambertMaterial({ vertexColors: true });
    const palmMat = new T.MeshLambertMaterial({ map: images.palm, vertexColors: true, side: T.DoubleSide });
    // Deep bays, sills and blinds remain visible high on the simplified skyline shells.
    farMat.onBeforeCompile = (shader) => {
        const varying = "varying vec3 buildingPoint; varying vec3 buildingNormal;\n";
        shader.vertexShader =
            varying +
            shader.vertexShader.replace(
                "#include <begin_vertex>",
                "#include <begin_vertex>\nbuildingPoint=position;buildingNormal=normal;",
            );
        shader.fragmentShader =
            varying +
            shader.fragmentShader.replace(
                "#include <color_fragment>",
                `#include <color_fragment>
            float wall=1.-smoothstep(.25,.68,abs(normalize(buildingNormal).y));
            float along=abs(buildingNormal.x)>abs(buildingNormal.z)?buildingPoint.z:buildingPoint.x;
            vec2 bay=vec2(along/2.25,(buildingPoint.y+.3)/3.);
            vec2 edge=min(fract(bay),1.-fract(bay));vec2 aa=clamp(fwidth(bay),vec2(.015),vec2(.14));
            vec2 pane=smoothstep(vec2(.09,.17)-aa,vec2(.09,.17)+aa,edge);
            float blind=fract(sin(dot(floor(bay),vec2(23.1,71.3)))*944.7);
            vec3 glazing=mix(vec3(.095,.205,.225),vec3(.25,.34,.31),blind);
            diffuseColor.rgb=mix(diffuseColor.rgb,glazing,.77*wall*pane.x*pane.y);`,
            );
    };
    const teal = 0x41877d,
        cream = 0xe4cfaa,
        bronze = 0xb88751,
        dark = 0x324846;
    const cache = new WeakMap();
    function canonical(source) {
        if (cache.has(source)) return cache.get(source);
        let g = source.index ? source.toNonIndexed() : source.clone();
        for (const a of Object.keys(g.attributes))
            if (!["position", "normal", "uv", "color"].includes(a)) g.deleteAttribute(a);
        if (!g.attributes.normal) g.computeVertexNormals();
        const count = g.attributes.position.count,
            c = g.attributes.color,
            rgb = new Float32Array(count * 3);
        if (c) {
            for (let i = 0; i < count; i++) {
                rgb[i * 3] = c.getX(i);
                rgb[i * 3 + 1] = c.getY(i);
                rgb[i * 3 + 2] = c.getZ(i);
            }
        } else rgb.fill(1);
        g.setAttribute("color", new T.BufferAttribute(rgb, 3));
        if (!g.attributes.uv) g.setAttribute("uv", new T.Float32BufferAttribute(new Float32Array(count * 2), 2));
        cache.set(source, g);
        return g;
    }
    function part(geo, mat, x, y, z, sx = 1, sy = 1, sz = 1, yaw = 0, tint = 0xffffff, rz = 0) {
        if (!geo) throw new Error("Missing city kit mesh");
        const geom = canonical(geo).clone();
        transform.position.set(x, y, z);
        transform.rotation.set(0, yaw, rz, "YXZ");
        transform.scale.set(sx, sy, sz);
        transform.updateMatrix();
        geom.applyMatrix4(transform.matrix);
        visibility.part(owner, geo, transform.matrix, geo === cube && yaw === 0 && rz === 0);
        if (tint !== 0xffffff) {
            const c = new T.Color(tint),
                colors = geom.attributes.color;
            for (let i = 0; i < colors.count; i++)
                colors.setXYZ(i, colors.getX(i) * c.r, colors.getY(i) * c.g, colors.getZ(i) * c.b);
        }
        const size = mat === farMat ? 64 : 28,
            key = mat.uuid + "/" + Math.floor(x / size) + "/" + Math.floor(z / size);
        if (!bins.has(key)) bins.set(key, { mat, geos: [], owners: [] });
        bins.get(key).geos.push(geom);
        bins.get(key).owners.push(owner);
        return geom;
    }
    const box = (x, y, z, w, h, d, c, angle = 0) => part(cube, paint, x, y, z, w, h, d, angle, c);
    const post = (x, y, z, w, h, c) => part(rod, paint, x, y, z, w, h, w, 0, c);
    function mass(x, z, w, d, h) {
        footprint(x, z, w, d, h);
    }
    function baseFootprint(geometry) {
        const base = new T.Box3(), p = new T.Vector3(), vertices = geometry.attributes.position;
        for (let i = 0; i < vertices.count; i++) {
            if (vertices.getY(i) <= 2) base.expandByPoint(p.fromBufferAttribute(vertices, i));
        }
        if (base.isEmpty()) return;
        const centre = base.getCenter(p);
        mass(centre.x, centre.z, base.max.x - base.min.x, base.max.z - base.min.z, base.max.y);
    }
    function floorPlane(x, y, z, w, d, color, level) {
        const plane = new T.Mesh(new T.PlaneGeometry(w, d), new T.MeshLambertMaterial({ color }));
        plane.rotation.x = -Math.PI / 2;
        plane.position.set(x, y, z);
        plane.receiveShadow = true;
        plane.userData.level = level;
        picks.push(plane);
        if (level > 0) {
            part(paving, paint, x, y, z, w, 1, d, 0, color);
            visibility.standalone(owner, plane, false);
        } else scene.add(plane);
        return plane;
    }
    const ground = floorPlane(0, -0.015, -1, 230, 190, 0xd2c2a5, 0);
    // Offset limestone courses and fine joints give squad-scale movement a metre reference.
    const tile = document.createElement("canvas");
    tile.width = 512;
    tile.height = 512;
    const g = tile.getContext("2d");
    g.fillStyle = "#aa9c87";
    g.fillRect(0, 0, 512, 512);
    let seed = 6187;
    const rnd = () => (seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0) / 4294967296;
    for (let row = 0; row < 8; row++)
        for (let col = -1; col < 5; col++) {
            const x = (col + (row % 2) * 0.5) * 128;
            const shade = Math.floor(rnd() * 11);
            g.fillStyle = "rgb(" + (218 + shade) + "," + (207 + shade) + "," + (185 + shade) + ")";
            g.fillRect(x + 1, row * 64 + 1, 126, 62);
        }
    for (let i = 0; i < 14000; i++) {
        g.fillStyle = rnd() > 0.4 ? "rgba(91,76,58,.10)" : "rgba(255,255,234,.24)";
        g.fillRect(rnd() * 512, rnd() * 512, 1.5, 1.2);
    }
    const tileMap = new T.CanvasTexture(tile);
    tileMap.colorSpace = T.SRGBColorSpace;
    tileMap.wrapS = tileMap.wrapT = T.RepeatWrapping;
    tileMap.repeat.set(230 / 7.5, 190 / 7.5);
    tileMap.anisotropy = 4;
    ground.material.map = tileMap;
    box(0, 0.002, 0.5, 112, 0.026, 8, 0x69716b);
    for (const z of [-3.65, 4.65]) {
        box(0, 0.049, z, 112, 0.09, 0.3, 0xe2dac4);
        box(0, 0.048, z + (z > 0 ? 0.34 : -0.34), 112, 0.033, 0.09, bronze);
    }
    for (const z of [-1.5, -0.12, 1.35, 2.73]) {
        box(0, 0.032, z, 112, 0.038, 0.13, 0x434d48);
        box(0, 0.057, z, 112, 0.02, 0.055, 0xc4c2ad);
    }
    // Wayfinding is built into the two crossings, with enamel discs set into the paving.
    for (const x of [-10, 21])
        for (let j = 0; j < 8; j++) part(rod, paint, x, 0.06, -3 + j * 1.07, 0.25, 0.035, 0.25, 0, 0xb8d7bc);
    for (const z of [6.8, 17.1, -5.5]) box(-1, 0.014, z, 78, 0.025, 0.085, teal);
    for (const x of [-27, -5, 11, 29]) {
        box(x, 0.019, 12, 0.075, 0.028, 9.8, bronze);
    }
    function bay(id, x, z, angle = 0, h = 1) {
        building(id, () => part(meshes[id], ceramic, x, 0, z, 1, h, 1, angle));
        const off = new T.Vector3(0, 0, -3.6).applyAxisAngle(new T.Vector3(0, 1, 0), angle);
        const turned = Math.abs(Math.sin(angle)) > 0.8;
        mass(x + off.x, z + off.z, turned ? 7.4 : 5.85, turned ? 5.85 : 7.4, 9 * h);
    }
    for (const [i, x] of [-46, -40, -34, -28, -22, -16, 3, 9, 27, 33, 39, 45].entries())
        bay(["DispatchBay", "RibbonBay", "SortingVault", "BookingVault"][i % 4], x, -7);
    building("Clock tower", () => part(meshes.ClockTower, ceramic, -7, 0, -10, 1, 1, 1));
    mass(-7, -10, 6.4, 6.4, 29);
    building("Rotunda", () => part(meshes.Rotunda, ceramic, 11, 0, -23, 1.32, 1.35, 1.32));
    mass(11, -23, 7, 7, 12);
    for (const x of [-45, -39, -33, -17, -11, 28, 34, 40])
        bay("RibbonBay", x, 21, Math.PI, 0.63 + (x > 20 ? 0.28 : 0));
    for (const x of [-44, -38, -32, -14, -8, -2, 4, 10, 32, 38, 44]) bay("DispatchBay", x, -28, 0, 0.8);
    // Narrow side street and two passages provide deliberate foreground occluders.
    for (const z of [9, 15]) bay("DispatchBay", -36, z, Math.PI / 2, 0.78);
    for (const z of [9, 15]) bay("RibbonBay", 46, z, -Math.PI / 2, 0.86);
    for (const [x, z] of [
        [-12, 20],
        [29, 19],
        [-32, -6],
    ])
        building("Florist", () => baseFootprint(part(meshes.FloristBay, shop, x, 0.05, z, 1, 0.88, 1, Math.PI)));
    for (const [x, z] of [
        [-6, 15.7],
        [8.9, 13.9],
        [-20, 6.8],
    ]) {
        part(meshes.FlowerBarrow, produce, x, 0.03, z, 0.85, 0.85, 0.85, 0.27);
        mass(x, z, 1.6, 1.05, 1.1);
    }
    for (const [x, z, yaw] of [
        [-17, 7, 0],
        [11, 7, 0],
        [29, -5, Math.PI],
        [-32, -5, Math.PI],
        [5, 17, 0],
    ])
        part(meshes.Bench, ceramic, x, 0.03, z, 1, 1, 1, yaw);
    for (const [x, z] of [
        [-12, 8],
        [11, 16],
        [-33, 6],
        [30, -5],
    ])
        part(meshes.LetterBox, ceramic, x, 0.02, z, 0.8, 0.8, 0.8);
    for (const [x, z] of [
        [-25, 17],
        [6.5, -5.8],
        [31, 16],
    ])
        part(meshes.ParcelTrolley, ceramic, x, 0.025, z, 1, 1, 1, 0.5);
    function palm(x, z, s = 1) {
        box(x, 0.21, z, 1.55, 0.4, 1.55, cream);
        box(x, 0.42, z, 1.3, 0.065, 1.3, 0x545949);
        for (const id of ["Gameplay_bark", "Gameplay_foliage"]) {
            const geom = meshes[id] || meshes[id.replace("_", " ")];
            part(geom, palmMat, x, 0.42, z, s * 0.88, s * 0.88, s * 0.88, x * 0.47);
        }
    }
    for (const x of [-41, -30, -19, -2, 10, 29, 41]) {
        palm(x, 5.8, 0.87 + (x % 3) * 0.025);
        if (x !== -2) palm(x + 1, -5.6, 0.92);
    }
    function lamp(x, z) {
        post(x, 0.24, z, 0.39, 0.45, dark);
        post(x, 2.5, z, 0.12, 4.8, teal);
        post(x, 4.85, z, 0.47, 0.13, bronze);
        part(sphere, paint, x, 5.07, z, 0.49, 0.5, 0.49, 0, 0xffe9b5);
    }
    for (const x of [-42, -24, -4, 14, 34, 48]) {
        lamp(x, 5.25);
        lamp(x - 4, -4.9);
    }
    function walkwaySpan(rect, level, alongX) {
        const y = levels[level],
            { x, z, w, d } = rect;
        box(x, y - 0.4, z, w, 0.75, d, teal);
        box(x, y - 0.64, z, w + 0.12, 0.13, d + 0.12, bronze);
        floorPlane(x, y + 0.012, z, w, d, 0xe4d7bb, level);
        const length = alongX ? w : d;
        const half = (alongX ? d : w) * 0.5 - 0.13;
        for (const edge of [-half, half]) {
            const xx = x + (alongX ? 0 : edge),
                zz = z + (alongX ? edge : 0);
            box(xx, y + 0.05, zz, alongX ? length : 0.12, 0.1, alongX ? 0.12 : length, cream);
            for (const h of [0.43, 0.96])
                box(xx, y + h, zz, alongX ? length : 0.065, 0.055, alongX ? 0.065 : length, h > 0.5 ? bronze : teal);
            for (let k = -length * 0.5 + 0.45; k < length * 0.5; k += 2.45)
                box(xx + (alongX ? k : 0), y + 0.51, zz + (alongX ? 0 : k), 0.085, 0.98, 0.085, teal);
        }
    }
    function walkway(rect, level, alongX) {
        const length = alongX ? rect.w : rect.d;
        const count = Math.round(length / 8), span = length / count;
        for (let i = 0; i < count; i++) {
            const offset = (i + 0.5) * span - length * 0.5;
            const bay = alongX ? { ...rect, x: rect.x + offset, w: span } : { ...rect, z: rect.z + offset, d: span };
            building("Elevated walk", () => walkwaySpan(bay, level, alongX), levels[level]);
        }
    }
    walkway(tramDeck, 1, false);
    walkway(skyDeck, 2, true);
    for (const a of lifts) {
        const high = levels[a.stops[a.stops.length - 1]];
        // Side frames leave the actual landing and its sightline open.
        for (const dx of [-1.55, 1.55]) {
            box(a.x + dx, high / 2, a.z, 0.32, high, 0.45, teal);
            box(a.x + dx, high / 2, a.z + 0.3, 0.075, high, 0.06, bronze);
        }
        for (const l of a.stops) {
            const y = levels[l];
            box(a.x, y + 0.065, a.z, 2.55, 0.09, 1.85, 0xc1b083);
            box(a.x, y + 0.12, a.z, 2.25, 0.065, 1.55, 0x6c9991);
        }
    }
    function sign(words, x, y, z, angle = 0, w = 5) {
        const canvas = document.createElement("canvas");
        canvas.width = 640;
        canvas.height = 96;
        const ctx = canvas.getContext("2d");
        ctx.fillStyle = "#234e50";
        ctx.fillRect(0, 0, 640, 96);
        ctx.strokeStyle = "#c5a674";
        ctx.lineWidth = 3;
        ctx.strokeRect(5, 5, 630, 86);
        ctx.fillStyle = "#f6e8c8";
        ctx.textAlign = "center";
        ctx.textBaseline = "middle";
        ctx.font = "bold 40px Georgia";
        ctx.fillText(words, 320, 49, 600);
        const map = new T.CanvasTexture(canvas);
        map.colorSpace = T.SRGBColorSpace;
        map.anisotropy = 4;
        const m = new T.Mesh(
            new T.PlaneGeometry(w, (w * 96) / 640),
            new T.MeshLambertMaterial({ map, side: T.DoubleSide }),
        );
        m.position.set(x, y, z);
        m.rotation.y = angle;
        scene.add(m);
        const facade = visibility.closest(m.position, 4);
        if (facade) visibility.standalone(facade, m);
    }
    sign("MERIDIAN  AIR  POST", -1.3, 4.45, -5.75, 0, 8);
    sign("FLOWER  EXCHANGE", -12, 3.75, 20.31, Math.PI, 5);
    sign("PLATFORM  04", 18, 9.03, 21.04, 0, 5);
    sign("SKY  CONCOURSE", -2, 23.64, -11.94, 0, 8);
    const towerTypes = [
        "CivicFins",
        "StepSpire",
        "Terrace",
        "Lookout",
        "Skyport",
        "Needle",
        "Planetarium",
        "Starburst",
    ];
    for (let i = 0; i < 72; i++) {
        const a = (TAU * (i % 24)) / 24 + Math.floor(i / 24) * 0.081,
            radius = 57 + Math.floor(i / 24) * 27 + ((i * 17) % 11);
        const x = Math.cos(a) * radius,
            z = Math.sin(a) * radius,
            geo = meshes[towerTypes[(i * 7 + Math.floor(i / 8)) % towerTypes.length]];
        geo.computeBoundingBox();
        const bb = geo.boundingBox,
            size = bb.getSize(new T.Vector3());
        const w = (i % 5 === 0 ? 15 : 8) + ((i * 11) % 8),
            h = 17 + ((i * 13) % 39) + Math.floor(i / 24) * 6;
        const f = w / Math.max(size.x, size.z);
        const tower = building("Skyline tower", () =>
            part(geo, farMat, x, (-bb.min.y * h) / size.y, z, f, h / size.y, f, (i % 7) * 0.23, 0xffffff));
        // The inner skyline meets the walkable fringe. Use its base footprint, below the projecting crowns.
        baseFootprint(tower);
    }
    // Backstreet blocks fill the space between the far towers and near façades.
    for (let z = -65; z <= 61; z += 14)
        for (let x = -70; x <= 70; x += 14) {
            if (Math.abs(x) < 50 && z > -37 && z < 34) continue;
            const h = 6 + Math.floor(rnd() * 10),
                w = 7 + rnd() * 4,
                d = 7 + rnd() * 3;
            building("Backstreet block", () => {
                part(cube, farMat, x, h / 2, z, w, h, d, 0, 0xd5cbb4);
                for (let y = 2; y < h - 1; y += 3) part(cube, farMat, x, y, z, w + 0.045, 0.68, d + 0.045, 0, 0x729995);
                part(cube, farMat, x, h + 0.3, z, w * 0.64, 0.6, d * 0.74, 0, cream);
            });
            mass(x, z, w, d, h);
        }
    // A working elevated rail behind the clock gives moving reference points at two depths.
    box(0, 14.2, -35, 129, 0.55, 2.55, 0xa3b9a9);
    for (const x of [-60, -42, -24, -6, 12, 30, 48, 62]) {
        box(x, 7, -35, 1, 14, 1.05, 0xc9bd9c);
        box(x, 13.8, -35, 2, 0.75, 2.8, teal);
    }
    for (const { mat, geos, owners } of bins.values()) {
        const joined = mergeGeometries(geos, false);
        if (!joined) throw new Error("Could not batch city meshes");
        const mesh = new T.Mesh(joined, mat);
        mesh.castShadow = mat !== farMat;
        mesh.receiveShadow = mat !== farMat;
        mesh.matrixAutoUpdate = false;
        scene.add(mesh);
        visibility.batch(mesh, geos, owners);
        if (mat === produce) streetProps.push(mesh);
        geos.forEach((q) => q.dispose());
    }
    // Vehicles retain a single body mesh each. The sky train and tram follow separate tracks.
    function vehicle(name, scale, x, y, z, color, type) {
        const mesh = new T.Mesh(meshes[name], new T.MeshLambertMaterial({ vertexColors: true, color }));
        mesh.rotation.y = Math.PI / 2;
        mesh.scale.setScalar(scale);
        mesh.position.set(x, y, z);
        scene.add(mesh);
        traffic.push({ mesh, x, y, z, type });
    }
    const bodyParts = [];
    const tram = library.models.tram.scene;
    tram.updateMatrixWorld(true);
    tram.traverse((node) => {
        if (!node.isMesh || node.material.name.includes("Decal")) return;
        const g = canonical(node.geometry).clone();
        g.applyMatrix4(node.matrixWorld);
        const cols = g.attributes.color,
            base = node.material.color;
        for (let i = 0; i < cols.count; i++) cols.setXYZ(i, base.r, base.g, base.b);
        bodyParts.push(g);
    });
    const tramGeometry = mergeGeometries(bodyParts, false);
    bodyParts.forEach((g) => g.dispose());
    tramGeometry.computeBoundingBox();
    const bounds = tramGeometry.boundingBox,
        dim = bounds.getSize(new T.Vector3());
    const tramScale = 12.6 / Math.max(dim.x, dim.z),
        streetTram = new T.Mesh(tramGeometry, paint);
    streetTram.scale.setScalar(tramScale);
    streetTram.position.set(0, 0.065 - bounds.min.y * tramScale, 1.98);
    const tramHeading = dim.z > dim.x ? Math.PI / 2 : 0;
    streetTram.rotation.y = tramHeading;
    scene.add(streetTram);
    traffic.push({ mesh: streetTram, x: 0, y: streetTram.position.y, z: 1.98, type: "tram", heading: tramHeading });
    vehicle("RailCoach", 0.74, -12, 15.04, -35, 0xf0dbb9, "train");
    vehicle("RailCoach", 0.74, -26, 15.04, -35, 0xf0dbb9, "train");
    for (let i = 0; i < 5; i++)
        vehicle(i % 2 ? "TealCab" : "CoralCab", 0.68, i * 24 + 4, 0.54, -2.85, 0xffffff, "taxi");
    bakeWalks();
    return {
        picks,
        streetProps,
        traffic,
        update(t) {
            for (const v of traffic) {
                const speed = v.type === "tram" ? 3.5 : v.type === "train" ? 5.4 : -5.9;
                v.mesh.position.x = ((((v.x + t * speed + 700) % 132) + 132) % 132) - 66;
                v.mesh.rotation.y = v.heading ?? (speed > 0 ? Math.PI / 2 : -Math.PI / 2);
            }
        },
    };
}
