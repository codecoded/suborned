import { expect, test } from "bun:test";
import * as T from "three";
import { batch } from "./kit.js";
import { tower } from "./towers.js";
import { localTowers } from "./tower-sites.js";
import { frontages } from "./street-buildings.js";
import { masses, canStand, pt, network } from "./plan.js";

function model(build) {
    const scene = new T.Scene(),
        kit = batch(scene);
    build(kit);
    const setClay = kit.finish();
    scene.updateMatrixWorld(true);
    return { scene, setClay };
}
function hit(scene, start, direction, far) {
    return new T.Raycaster(new T.Vector3(...start), new T.Vector3(...direction), 0.001, far).intersectObjects(
        scene.children,
    )[0];
}

test("the archive blades, inhabited skybridge and observation lens have actual open sections", () => {
    for (const [kind, x, opening, solid] of [
        ["archive", 0, 0.86, 0.65],
        ["skybridge", 0, 0.56, 0.737],
        ["beacon", 0.3, 0.6, 0.788],
    ]) {
        const site = localTowers.find((t) => t.kind === kind),
            { scene } = model((k) => tower(k, site, true));
        const height = (f) => (site.base ?? 0) + (site.h - (site.base ?? 0)) * f;
        const through = (f) => hit(scene, [site.x + site.w * x, height(f), site.z + site.d], [0, 0, -1], site.d * 2);
        expect(through(opening)).toBeUndefined();
        expect(through(solid)).toBeDefined();
    }
});

test("all four Pylon Row fins bear on solid stone and stand clear of the observation hall windows", () => {
    const site = localTowers.find((s) => s.kind === "beacon");
    const parts = [], material = new T.MeshBasicMaterial({ side: T.DoubleSide });
    tower({ put(geometry, x, y, z, _color, options) {
        const mesh = new T.Mesh(geometry, material);
        mesh.position.set(x, y, z);
        mesh.updateMatrixWorld();
        parts.push({ mesh, box: new T.Box3().setFromObject(mesh, true), windows: !!options.floors });
    } }, site, true);
    const fins = parts.filter(({ box, windows }) => !windows && box.min.y > 0 && box.min.y < site.h * .15 && box.max.y > site.h * .70);
    expect(fins).toHaveLength(4);
    const stone = parts.filter((p) => !p.windows && !fins.includes(p)).map((p) => p.mesh);
    const hall = parts.filter((p) => p.windows).map((p) => p.mesh);
    const ray = new T.Raycaster();
    for (const { mesh, box } of fins) {
        const bottom = box.min.y, vertices = mesh.geometry.attributes.position;
        const p = new T.Vector3(), out = new T.Vector3();
        for (let i = 0; i < vertices.count; i++) {
            mesh.localToWorld(p.fromBufferAttribute(vertices, i));
            if (Math.abs(p.y - bottom) > .001) continue;
            // A strip of stone must remain visible even past the outer corners of the foot.
            out.set(p.x - site.x, 0, p.z - site.z).normalize();
            p.addScaledVector(out, .10);
            p.y += .08;
            ray.set(p, new T.Vector3(0, -1, 0));
            const seat = ray.intersectObjects(stone, false)[0];
            expect(seat?.face.normal.y ?? 0).toBeGreaterThan(.98);
            expect(seat.distance).toBeLessThan(.12);
        }
        const side = Math.sign(box.getCenter(p).x - site.x);
        const band = box.getSize(p).z;
        for (const fraction of [-.35, 0, .35]) {
            const z = (box.min.z + box.max.z) * .5 + fraction * band;
            for (const y of [bottom + .75, bottom + 3.75, bottom + 6.5]) {
                ray.set(new T.Vector3(site.x, y, z), new T.Vector3(side, 0, 0));
                const backOfFin = ray.intersectObject(mesh)[0], window = ray.intersectObjects(hall, false).at(-1);
                expect(window).toBeDefined();
                expect(backOfFin.distance - window.distance).toBeGreaterThan(.30);
            }
        }
    }
});

test("press hall teeth register from above, the Records porch is reachable and the clock bridge has headroom", () => {
    const { scene } = model(frontages);
    const {
        rect: [left, back, w, d],
    } = masses.find((m) => m.id === "newsroom");
    const top = (x) => hit(scene, [x, 16, back + d / 2], [0, -1, 0], 16).point.y;
    for (let i = 0; i < 3; i++)
        expect(top(left + ((i + 0.83) * w) / 3) - top(left + ((i + 0.1) * w) / 3)).toBeGreaterThan(2.8);
    const {
        rect: [x, z, width, depth],
    } = masses.find((m) => m.id === "clock_hall");
    for (const y of [1.65, 24.25, 25.8, 26.35]) {
        for (const dx of [-1.4, 0, 1.4])
            expect(hit(scene, [x + width / 2 + dx, y, z + depth + 0.12], [0, 0, -1], depth + 0.18)).toBeUndefined();
    }
    const route = network().route(pt(-40, -23), pt(-40, -35));
    expect(route?.at(-1)).toEqual(pt(-40, -35));
    expect(route.some((p) => Math.abs(p.x - (x + width / 2)) < 2.6 && p.z === -32)).toBe(true);
    expect(canStand(-75, -15, 0)).toBe(true);
    expect(hit(scene, [-73.45, 1.55, -15], [-1, 0, 0], 1.8)).toBeUndefined();
    const door = pt(0, -6),
        path = network().route(pt(0, -1), door);
    expect(path?.at(-1)).toEqual(door);
    expect(canStand(0, -7.3, 0)).toBe(false);
    const doorWall = hit(scene, [0, 1.62, -3.3], [0, 0, -1], 4);
    expect(doorWall.distance).toBeGreaterThan(3.1);
});

test("plain clay reuses the same static geometry and restores the original finishes", () => {
    const { scene, setClay } = model(frontages);
    const originals = scene.children.map((mesh) => [mesh, mesh.geometry, mesh.material]);
    setClay(true);
    expect(scene.children.length).toBe(originals.length);
    for (const [mesh, geometry, finish] of originals) {
        expect(mesh.geometry).toBe(geometry);
        if (finish.transparent) {
            expect(mesh.material).toBe(finish);
            continue;
        }
        expect(mesh.material).not.toBe(finish);
        expect(mesh.material.map).toBeNull();
    }
    setClay(false);
    for (const [mesh, , finish] of originals) expect(mesh.material).toBe(finish);
});
