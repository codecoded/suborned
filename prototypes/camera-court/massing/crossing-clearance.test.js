import { expect, test } from "bun:test";
import { Box3, Raycaster, Scene, Vector3 } from "three";
import { buildDistrict } from "./district.js";
import { districtInterests } from "./quarter-interests.js";
import { canStand, signalCrossings } from "./plan.js";
import { streetHeight } from "./terraces.js";

test("the full width of every marked crossing continues into four metres of clear pavement", () => {
    const scene = new Scene();
    buildDistrict(scene, true, {originalLandmarks:true, originalFountain:true, furnishedCafe:true, liveCrossings:true});
    districtInterests(scene);
    scene.updateMatrixWorld(true);
    const meshes = scene.children.filter(m => m.isMesh).map(m => [m, new Box3().setFromObject(m)]);
    for (const {at:[x,z], axis, span, width, road} of signalCrossings) {
        const along = new Vector3(Number(axis === "x"),0,Number(axis === "z"));
        const across = new Vector3(along.z,0,-along.x);
        const centre = new Vector3(x,0,z);
        const reach = span/2 + 4;
        const extent = along.clone().multiplyScalar(reach).addScaledVector(across.clone(),width/2);
        const box = new Box3().setFromCenterAndSize(centre.clone().setY(1),
            new Vector3(2*Math.abs(extent.x),2,2*Math.abs(extent.z)));
        const nearby = meshes.filter(([,bounds]) => bounds.intersectsBox(box)).map(([mesh]) => mesh);
        const samples = Math.ceil(width/.24);
        for (let i=0; i<=samples; i++) {
            const origin = centre.clone().addScaledVector(across,(width-.002)*(i/samples-.5));
            for (const side of [-1,1]) {
                const dir = along.clone().multiplyScalar(side);
                for (let step=0; step<=Math.ceil(reach*4); step++) {
                    const p = origin.clone().addScaledVector(dir,Math.min(step*.25,reach));
                    expect(canStand(p.x,p.z,0) && streetHeight(p.x,p.z)<.025, `${road} footpath at ${p.x},${p.z}`).toBe(true);
                }
                for (const y of [.2,.9,1.75]) {
                    const hit = new Raycaster(origin.clone().setY(y),dir,0,reach).intersectObjects(nearby,false)[0];
                    expect(hit?.object.name, `${road} at ${x},${z} intersects ${hit?.point.toArray()}`).toBeUndefined();
                }
            }
        }
    }
});
