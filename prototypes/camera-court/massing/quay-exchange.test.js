import { test, expect } from "bun:test";
import * as T from "three";
import { quayMetalwork, quayTiers } from "./quay-exchange.js";

test("the Exchange roofs roll down in elevation and the phone hood climbs to the operator's bow", () => {
    const tiers = quayTiers(4.15, 8.75, 21.3);
    const roofs = [], trim = [];
    const material = new T.MeshBasicMaterial({ side: T.DoubleSide });
    quayMetalwork(tiers, (stock, mesh) => {
        if (stock === "roof") roofs.push(new T.Mesh(mesh, material));
        if (stock === "gilt") trim.push(new T.Mesh(mesh, material));
    });
    function top(meshes, across, along, height, depth) {
        const ray = new T.Raycaster(new T.Vector3(across, height, along), new T.Vector3(0, -1, 0), 0, depth);
        return ray.intersectObjects(meshes, false)[0]?.point.y;
    }
    for (const t of tiers) {
        const across = (t[2] + t[3]) / 2;
        const shoulder = top(roofs, across, t[0] + .10, t[5] + .15, 1.35);
        expect(shoulder).toBeGreaterThan(t[5] - t[8] - .01);
        expect(shoulder).toBeLessThan(t[5] - .30);
        // The court strip and flat roof still meet beside the stair opening.
        expect(top(roofs, t[2] + .16, t[0] + 1.40, t[5] + .15, .35)).toBeCloseTo(t[5], 2);
    }
    expect(top(trim, -2.075 - .216, -3.7, 5.85, .65)).toBeCloseTo(5.48, 1);
    expect(top(trim, -2.075 - .67, 2.90, 8.40, .65)).toBeCloseTo(8.10, 1);
});
