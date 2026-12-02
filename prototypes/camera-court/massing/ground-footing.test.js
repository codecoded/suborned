import { expect, test } from "bun:test";
import { BoxGeometry, Mesh, Raycaster, Scene, Vector3 } from "three";
import { groundSurvey, footing } from "./ground-footing.js";
import { buildDistrict } from "./district.js";

const down = new Vector3(0,-1,0);
test("the paving course follows asphalt and sidewalk without bridging the kerb",()=>{
    const survey=groundSurvey();
    const add=(width,x,y)=>survey.record(new BoxGeometry(width,.1,10).translate(x,y-.05,0).toNonIndexed());
    add(8,0,-.15);
    add(3,1.5,0);
    const outline=[[-2,1],[2,1],[2,-1],[-2,-1]];
    let mesh;
    footing(g=>{mesh=new Mesh(g);},survey.heightAt,0,0,outline,.14);
    for (const [x,grade] of [[-1.5,-.15],[1.5,0]]) {
        expect(survey.heightAt(x,1.1)).toBeCloseTo(grade);
        const height=new Raycaster(new Vector3(x,.50,1.12),down).intersectObject(mesh)[0]?.point.y;
        expect(height).toBeGreaterThan(grade);
        expect(height).toBeLessThan(grade+.018);
    }
    const p=mesh.geometry.attributes.position, index=mesh.geometry.index, uv=mesh.geometry.attributes.uv;
    for(let t=0;t<index.count;t+=3) {
        const tri=[0,1,2].map(i=>index.getX(t+i));
        if(uv.getY(tri[0])> -10.35) continue;
        const y=tri.map(i=>p.getY(i));
        expect(Math.max(...y)-Math.min(...y)).toBeLessThan(.025);
    }
    mesh.geometry.dispose();mesh.material.dispose();
});

test("the Rocket Lane arcade and adjacent pier both reach the gravel in the street view",()=>{
    const scene=new Scene();
    buildDistrict(scene,true,{furnishedCafe:true, originalFountain:true, encodeFinishes:true});
    scene.updateMatrixWorld(true);
    const cast=(x,y,z,dir)=>new Raycaster(new Vector3(x,y,z),dir,0,5).intersectObjects(scene.children,false);
    expect(cast(21.45,.4,33.1,down)[0]?.point.y).toBeCloseTo(-.49,2);
    const south=new Vector3(0,0,-1);
    for(const [x,z] of [[21.45,34.2],[23.703,34.4]]) {
        for(const height of [-.47,-.29,-.05]) {
            const hit=cast(x,height,z,south)[0];
            expect(hit, "A horizontal ray under the original wall base must now hit its footing").toBeDefined();
            expect(hit.distance).toBeLessThan(3.);
        }
    }
});
