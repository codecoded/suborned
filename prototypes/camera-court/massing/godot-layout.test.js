import { expect, test } from "bun:test";
import { mkdtempSync, readFileSync, rmSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { Raycaster, Scene, Vector3 } from "three";
import { buildDistrict } from "./district.js";
import { writeLayout } from "./godot-layout.js";
import { cafeMass, diningApron, edgeLights } from "./cafe-plan.js";

test("the café shares the street slabs while the market and gallery retain their paving", () => {
    const scene = new Scene();
    buildDistrict(scene, true, {furnishedCafe:true});
    scene.updateMatrixWorld(true);
    for (const [x,y,z,kind] of [[-68.9,0,-15,"solid__sidewalk"],[-63,0,-15,"solid__sidewalk"],
        [-79,1.2,24.3,"pavers__"],[-53,9.43,-24.8,"pavers__"]]) {
        const ray = new Raycaster(new Vector3(x, y + 0.06, z), new Vector3(0, -1, 0), 0, 0.1);
        const [top] = ray.intersectObjects(scene.children, false);
        expect(top?.object.name).toStartWith(kind);
    }
    const edgeX=diningApron.center[0]+diningApron.width/2;
    const down=(x,z)=>new Raycaster(new Vector3(x,.06,z),new Vector3(0,-1,0),0,.1).intersectObjects(scene.children);
    const strip=down(edgeX,cafeMass.doorZ).find(hit=>hit.object.name.startsWith("walnut__"));
    expect(strip.point.y).toBeCloseTo(.004,3);
    expect(strip.uv.y).toBeGreaterThan(0);
    for (const lamp of edgeLights)
        expect(down(lamp.x,lamp.z)[0].object.name).toStartWith("opal__cafe_edge");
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
