import { expect, test } from "bun:test";
import * as T from "three";
import { guideway } from "./skytrain-guideway.js";
import { rollingStock } from "./skytrain-stock.js";

test("the terminus is sealed at every LOD and the beam has no internal cable hardware", () => {
    const line = {
        id: "study",
        height: 24,
        length: 28,
        closed: false,
        pose: (z) => ({ x: 0, z, dx: 0, dz: 1, heading: 0 }),
    };
    const triangles = [];
    guideway(
        {
            nativeRailLods: true,
            railwaySection(g, x, y, z, id, tier) {
                const mesh = new T.Mesh(g);
                mesh.position.set(x, y, z);
                mesh.updateMatrixWorld();
                for (const zEnd of [0, line.length]) {
                    const sign = zEnd ? 1 : -1;
                    for (const dy of [-0.47, -1.12]) {
                        const ray = new T.Raycaster(
                            new T.Vector3(0, y + dy, zEnd + sign * 2),
                            new T.Vector3(0, 0, -sign),
                            0,
                            2.02,
                        );
                        expect(ray.intersectObject(mesh)[0]?.distance).toBeCloseTo(1.991, 2);
                    }
                }
                const pos = g.attributes.position;
                for (let i = 0; i < pos.count; i++) {
                    const inside = Math.abs(pos.getX(i)) < 0.395 && pos.getY(i) > -1.36 && pos.getY(i) < -0.83;
                    if (inside) throw Error("Hidden cable geometry inside a sealed beam");
                }
                triangles[tier] = g.index.count / 3;
                g.dispose();
                mesh.material.dispose();
            },
        },
        line,
    );
    expect(triangles[0]).toBeGreaterThan(triangles[1]);
    expect(triangles[1]).toBeGreaterThan(triangles[2]);
});

test("the moving consist sheds its interior and keeps the same cab and boarding datum", () => {
    const parts = rollingStock(),
        totals = [0, 0, 0];
    for (const [key, g] of Object.entries(parts)) {
        const tier = key.startsWith("far") ? 2 : key.startsWith("mid") ? 1 : 0;
        const root = key.replace(/^(mid|far)/, "").toLowerCase();
        totals[tier] += (g.index.count / 3) * { car: 3, door: 6, joint: 2, nose: 2, windows: 3, windshield: 2 }[root];
        if (root === "nose") {
            const position = g.attributes.position;
            let lowerBow = -Infinity;
            for (let i = 0; i < position.count; i++)
                if (Math.abs(position.getY(i) - 0.215) < 0.024) lowerBow = Math.max(lowerBow, position.getZ(i));
            expect(lowerBow).toBeCloseTo(5.52, 1);
        }
        g.dispose();
    }
    expect(totals[0]).toBeLessThan(36000);
    expect(totals[1]).toBeLessThan(8000);
    expect(totals[2]).toBeLessThan(400);
});
