import { expect, test } from "bun:test";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { Raycaster, Scene, Vector3 } from "three";
import { buildDistrict } from "./district.js";
import { writeLayout } from "./godot-layout.js";

test("the surface visible over the café apron, market and gallery takes the paving finish", () => {
    const scene = new Scene();
    buildDistrict(scene, true);
    scene.updateMatrixWorld(true);
    for (const [x, y, z] of [[-68.9, 0.016, -15], [-79, 1.2, 24.3], [-53, 9.43, -24.8]]) {
        const ray = new Raycaster(new Vector3(x, y + 0.06, z), new Vector3(0, -1, 0), 0, 0.1);
        const [top] = ray.intersectObjects(scene.children, false);
        expect(top?.object.name).toStartWith("pavers__");
    }
});

test("the playable Godot navigation, rail and camera data match the authored city", () => {
    const tmp = mkdtempSync(join(tmpdir(), "suborned-harbour-plan-"));
    try {
        const output = join(tmp, "harbour_plan.json");
        writeLayout(output);
        const shipped = new URL("../../airmail/game/records/harbour_plan.json", import.meta.url);
        expect(readFileSync(output).equals(readFileSync(shipped))).toBe(true);
    } finally {
        rmSync(tmp, { recursive: true, force: true });
    }
});
