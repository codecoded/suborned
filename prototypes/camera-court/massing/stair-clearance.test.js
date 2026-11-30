import { expect, test } from "bun:test";
import { Box3, Raycaster, Scene, Triangle, Vector3 } from "three";
import { buildDistrict } from "./district.js";
import { stairs, heights, canStand, network } from "./plan.js";
import { riserCount } from "./stair-plan.js";

// Inspect the triangles shipped to Godot, including buildings, braces, rails
// and foliage. A centre-line ray can miss an obstruction at shoulder height.
test("every landing and tread has 2.20 m of clear height across the walking width", () => {
    const scene = new Scene();
    buildDistrict(scene, true);
    scene.updateMatrixWorld(true);
    const tri = new Triangle(), meshBounds = new Box3(), triBounds = new Box3();
    for (const { a, b, name, width } of stairs) {
        const run = Math.hypot(b.x - a.x, b.z - a.z);
        const dx = (b.x - a.x) / run, dz = (b.z - a.z) / run;
        const rise = heights[b.level] - heights[a.level], count = riserCount(rise);
        const side = width / 2 - 0.18; // outside this, the stringer and rail occupy the edge
        const section = (s, t, y) => new Vector3(a.x + dx * s - dz * t, y, a.z + dz * s + dx * t);
        function clearance(from, to, floor) {
            return new Box3().setFromPoints([
                section(from + 0.001, -side, floor + 0.04), section(to - 0.001, side, floor + 2.20),
            ]);
        }
        const treads = Array.from({ length: count }, (_, i) =>
            clearance(i * run / count, (i + 1) * run / count, heights[a.level] + (i + 0.5) * rise / count));
        const spaces = [clearance(-2.0, 0, heights[a.level]), ...treads, clearance(run, run + 2.0, heights[b.level])];
        const bounds = spaces.reduce((box, s) => box.union(s), new Box3());
        const nearby = [];
        scene.traverse((mesh) => {
            if (!mesh.isMesh) return;
            const g = mesh.geometry, positions = g.getAttribute("position");
            if (!g.boundingBox) g.computeBoundingBox();
            meshBounds.copy(g.boundingBox).applyMatrix4(mesh.matrixWorld);
            if (meshBounds.max.y >= heights[a.level] - 0.05 && meshBounds.min.y <= heights[b.level] + 0.1 &&
                meshBounds.max.x >= bounds.min.x && meshBounds.min.x <= bounds.max.x &&
                meshBounds.max.z >= bounds.min.z && meshBounds.min.z <= bounds.max.z) nearby.push(mesh);
            if (!bounds.intersectsBox(meshBounds)) return;
            const index = g.index, size = index?.count ?? positions.count;
            for (let i = 0; i < size; i += 3) {
                tri.setFromAttributeAndIndices(positions, index ? index.getX(i) : i,
                    index ? index.getX(i + 1) : i + 1, index ? index.getX(i + 2) : i + 2);
                tri.a.applyMatrix4(mesh.matrixWorld);
                tri.b.applyMatrix4(mesh.matrixWorld);
                tri.c.applyMatrix4(mesh.matrixWorld);
                triBounds.makeEmpty().expandByPoint(tri.a).expandByPoint(tri.b).expandByPoint(tri.c);
                if (!bounds.intersectsBox(triBounds)) continue;
                const hit = spaces.findIndex((s) => s.intersectsBox(triBounds) && s.intersectsTriangle(tri));
                if (hit >= 0) throw new Error(`${name}, section ${hit} of ${spaces.length}: ${mesh.name} obstructs the stairs`);
            }
        });
        // Both sides of each nosing must bear on the intended surface, across
        // the width of the flight. A gap or a slab hiding a tread fails here.
        const ray = new Raycaster();
        const down = new Vector3(0, -1, 0);
        ray.far = 0.23;
        for (const [s, floor] of [[-1.99, heights[a.level]], [-0.02, heights[a.level]],
            [0.02, heights[a.level] + rise / (2 * count)], [run - 0.02, heights[b.level] - rise / (2 * count)],
            [run + 0.02, heights[b.level]], [run + 1.99, heights[b.level]]]) {
            for (const t of [-side, 0, side]) {
                ray.set(section(s, t, floor + 0.19), down);
                const hit = ray.intersectObjects(nearby, false)[0];
                expect(Math.abs((hit?.point.y ?? Infinity) - floor), `${name} footing at ${s}, ${t}`).toBeLessThan(0.04);
            }
        }
    }
});

test("each flight is accessible from both flat approaches with just that transfer available", () => {
    for (const flight of stairs) {
        const { a, b, width, name } = flight;
        const ux = Math.sign(b.x - a.x), uz = Math.sign(b.z - a.z);
        for (const [end, away] of [[a, -1], [b, 1]]) {
            for (const step of [0, 0.5, 1, 1.5, 2]) {
                for (const side of [-1, 0, 1]) {
                    const off = side * (width / 2 - 0.37);
                    const x = end.x + ux * away * step - uz * off, z = end.z + uz * away * step + ux * off;
                    expect(canStand(x, z, end.level), `${name} approach at ${x}, ${z}`).toBe(true);
                }
            }
        }
        const grid = network(canStand, [flight]);
        const lower = { ...a, x: a.x - ux, z: a.z - uz }, upper = { ...b, x: b.x + ux, z: b.z + uz };
        expect(grid.route(lower, upper), name).toContainEqual(b);
        expect(grid.route(upper, lower), name).toContainEqual(a);
    }
});
