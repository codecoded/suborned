import { test, expect } from "bun:test";
import * as T from "three";
import { batch } from "./kit.js";
import { canvasIvory, finish } from "./architectural-finishes.js";
import { parasolGore, timberBoard } from "./surface-uv.js";
import { stationFurniture, stations } from "./skytrain-route.js";
import { canStand, network, pt } from "./plan.js";
import { cafeMass, insideCafe, tables } from "./cafe-plan.js";
import { cornerCafe } from "./corner-cafe.js";
import { streetDining } from "./street-dining.js";
import { raisedEntrances } from "./raised-frontages.js";
import { recordsTreads } from "./records-stair.js";
import { recordsPortal } from "./records-flagship.js";
import { terraces, streetHeight, rocketCrossings, southPlot } from "./terraces.js";
import { createCell } from "./cell.js";
import { crossingKeeper } from "./crossing.js";

function model(build) {
    const scene = new T.Scene(),
        k = batch(scene);
    build(k);
    k.finish();
    scene.updateMatrixWorld(true);
    return scene;
}
const down = (scene, x, y, z, far) =>
    new T.Raycaster(new T.Vector3(x, y, z), new T.Vector3(0, -1, 0), 0.001, far).intersectObjects(scene.children);

test("the six Records shafts keep measured limestone wraps and close against the wall", () => {
    const scene = new T.Scene();
    const kit = batch(scene, true, true);
    kit.section("records");
    recordsPortal(kit, 0, 0, 17);
    kit.finish();
    const wraps = new Map();
    for (const mesh of scene.children) {
        const { position, uv, finish: grade } = mesh.geometry.attributes;
        if (!uv) continue;
        for (let i = 0; i < uv.count; i++) {
            if (uv.getY(i) > -17.99 || uv.getY(i) < -32) continue;
            expect(grade.getX(i)).toBe(finish.limestone);
            expect(-18 - uv.getY(i)).toBeCloseTo(position.getY(i), 5);
            const cut = Math.floor(uv.getX(i) / 2);
            const length = uv.getX(i) - 2 * cut;
            if (length < .0001) expect(position.getZ(i)).toBeLessThan(0);
            const end = position.getY(i) < .01 ? "foot" : "head";
            const wrap = wraps.get(cut) ?? { foot: 0, head: 0 };
            wrap[end] = Math.max(wrap[end], length);
            wraps.set(cut, wrap);
        }
    }
    expect(wraps.size).toBe(6);
    for (const wrap of wraps.values()) {
        expect(wrap.foot).toBeGreaterThan(1);
        expect(wrap.head/wrap.foot).toBeCloseTo(.21/.23, 5);
    }
});

test("every edge of a cut awning panel retains its fabric length around the curved frontage", () => {
    const scene = new T.Scene();
    const kit = batch(scene, true, true);
    kit.section("cafe");
    cornerCafe(kit, cafeMass, true);
    kit.finish();
    const colours = new Set(), pigment = new T.Color();
    const a=new T.Vector3(), b=new T.Vector3(), s=new T.Vector2(), t=new T.Vector2();
    let hasCoping = false, hasFlap = false;
    scene.traverse(part => {
        if (!part.isMesh) return;
        const { finish: grade, position, color, uv } = part.geometry.attributes;
        for (let i = 0; i < grade.count; i++) {
            const kind = grade.getX(i);
            if (kind === finish.porcelain) hasCoping = true;
            if (kind !== finish.canvas) continue;
            colours.add(pigment.fromBufferAttribute(color, i).getHex());
            const j=i%3===2 ? i-2 : i+1;
            const edge=a.fromBufferAttribute(position,i).distanceTo(b.fromBufferAttribute(position,j));
            const pattern=s.fromBufferAttribute(uv,i).distanceTo(t.fromBufferAttribute(uv,j));
            expect(Math.abs(pattern-edge)).toBeLessThan(.00005);
            if (Math.abs(position.getY(i) - 3.88) < .001) {
                hasFlap = true;
                expect(uv.getY(i)).toBeCloseTo(-1.125,5);
            }
        }
    });
    expect(colours).toEqual(new Set([canvasIvory, 0xb6352f]));
    expect(hasCoping && hasFlap).toBe(true);
});

test("timber ends and parasol gores carry their own material coordinates in metres", () => {
    const board=timberBoard(new T.BoxGeometry(3,.2,.5),[3,.2,.5],0,0).attributes;
    for (let i=0;i<board.position.count;i++) {
        expect(board.uv.getX(i)<-.5).toBe(Math.abs(board.normal.getX(i))>.92);
        if(board.normal.getY(i)>.9) {
            expect(board.uv.getX(i)).toBeCloseTo(board.position.getX(i)+1.5,5);
            expect(board.uv.getY(i)).toBeCloseTo(board.position.getZ(i)+.25,5);
        }
    }
    const gore=parasolGore(new T.ConeGeometry(1.4,.57,3,1,true,Math.PI,Math.PI/4)).toNonIndexed();
    const {position,uv}=gore.attributes;
    const a=new T.Vector3(), b=new T.Vector3(), u=new T.Vector2(), v=new T.Vector2();
    for(let i=0;i<position.count;i++) {
        const j=i%3===2 ? i-2 : i+1;
        const edge=a.fromBufferAttribute(position,i).distanceTo(b.fromBufferAttribute(position,j));
        expect(Math.abs(u.fromBufferAttribute(uv,i).distanceTo(v.fromBufferAttribute(uv,j))-edge)).toBeLessThan(.001);
    }
});

test("platform seats and canopy posts have separate footprints and leave the boarding aisle free", () => {
    for (const station of stations) {
        const furniture = stationFurniture.filter(item => Math.abs(item.z - station.z) < 10);
        const seats = furniture.filter(item => item.bench);
        const posts = furniture.filter(item => !item.bench);
        expect(seats.length).toBe(2);
        expect(posts.length).toBe(4);
        for (const seat of seats) {
            for (const post of posts) expect(Math.abs(post.x - seat.x)).toBeGreaterThan(1.48 + .26 + .5);
            expect(canStand(seat.x, seat.z, 2)).toBe(false);
            expect(canStand(seat.x, station.at.z, 2)).toBe(true);
        }
    }
});

test("the October café's re-entrant street court is open to the sky, with tables and chairs on the pavement", () => {
    const cafe = model((k) => cornerCafe(k, cafeMass)),
        patio = model(streetDining);
    expect(insideCafe(-71, -14)).toBe(false);
    expect(insideCafe(-71, -1.4)).toBe(true);
    expect(down(cafe, -71, 20, -14, 21)).toHaveLength(0);
    expect(down(cafe, -71, 20, -1.4, 21).length).toBeGreaterThan(0);
    expect(tables.length).toBe(8);
    for (const t of tables) {
        expect(insideCafe(t.x, t.z)).toBe(false);
        expect(canStand(t.x, t.z, 0)).toBe(false);
        expect(down(patio, t.x, 0.91, t.z, 0.22).length).toBeGreaterThan(0);
        for (const c of t.chairs) {
            expect(insideCafe(c.x, c.z)).toBe(false);
            expect(canStand(c.x, c.z, 0)).toBe(false);
            expect(down(patio, c.x, 0.68, c.z, 0.23).length).toBeGreaterThan(0);
        }
    }
    for (let x = -76; x <= -65; x += 0.4)
        for (const dz of [-0.9, 0, 0.9]) expect(canStand(x, cafeMass.doorZ + dz, 0)).toBe(true);
});

test("every stair has a real tread at the sampled walking height and a supported landing", () => {
    const env = model(raisedEntrances);
    for (const terrace of terraces) {
        for (const {
            rect: [x, z, w, d],
            h,
        } of terrace.treads) {
            const px = x + w / 2,
                pz = z + d / 2;
            const hit = down(env, px, h + 0.2, pz, 0.23);
            expect(hit.length).toBeGreaterThan(0);
            expect(hit[0].point.y).toBeCloseTo(h, 2);
            expect(Math.abs(streetHeight(px, pz) - h)).toBeLessThan(0.09);
        }
    }
});

test("Civic Records timber and its bronze edge meet above each stone riser at the planned height", () => {
    const terrace = terraces[0], spans = new Map();
    let edges = 0;
    recordsTreads({
        block() {},
        put(mesh, x, y, z, colour, material) {
            const {position, normal, uv} = mesh.attributes;
            mesh.computeBoundingBox();
            const box = mesh.boundingBox;
            if (material.surface === finish.bronze) {
                expect(box.max.y - box.min.y).toBeCloseTo(.008, 5);
                expect(box.max.z).toBeCloseTo(box.min.z, 5);
                edges++;
                return;
            }
            expect(material.surface).toBe(finish.walnut);
            expect(material.surfaceUV).toBe(true);
            const tread = terrace.treads.find(t => Math.abs(t.h - (y + box.max.y)) < .00001);
            expect(tread).toBeDefined();
            expect(z + box.min.z).toBeCloseTo(tread.rect[1], 5);
            expect(z + box.max.z).toBeCloseTo(tread.rect[1] + tread.rect[3] + .020, 5);
            for (let i = 0; i < position.count; i++) {
                expect(uv.getX(i) < -.5).toBe(Math.abs(normal.getX(i)) > .92);
            }
            if (!spans.has(tread)) spans.set(tread, []);
            spans.get(tread).push([x + box.min.x, x + box.max.x]);
        },
    }, terrace);
    expect(edges).toBe(terrace.treads.length * 3);
    for (const tread of terrace.treads) {
        const pieces = spans.get(tread);
        expect(pieces.length).toBe(3);
        expect(pieces[0][0]).toBeCloseTo(tread.rect[0] + .0015, 5);
        expect(pieces[2][1]).toBeCloseTo(tread.rect[0] + tread.rect[2] - .0015, 5);
        for (let i=1; i<pieces.length; i++) expect(pieces[i][0] - pieces[i-1][1]).toBeCloseTo(.003, 5);
    }
});

test("the squad climbs to all three terraces and can reach Rocket Market by either street crossing", () => {
    for (const [index, place] of [pt(0, -2), pt(-69, -26), pt(-74, 27)].entries()) {
        const cell = createCell(network());
        expect(cell.order(place)).toBe(true);
        let climbed = false;
        for (let i = 0; i < 8000 && cell.agents.some((a) => a.path.length); i++) {
            cell.tick(1 / 60, true);
            for (const a of cell.agents)
                if (a.level === 0 && !a.ride && !a.departure) {
                    expect(a.y).toBeCloseTo(streetHeight(a.x, a.z), 4);
                    if (a.y > 0.08 && a.y < terraces[index].h - 0.05) climbed = true;
                }
        }
        expect(climbed).toBe(true);
        expect(cell.agents.every((a) => !a.path.length && Math.abs(a.y - terraces[index].h) < 0.001)).toBe(true);
    }
    for (const [i, [left, , w]] of rocketCrossings.entries()) {
        const other = rocketCrossings[1 - i][0] + w / 2;
        const grid = network(
            (x, z, l) => canStand(x, z, l) && !(l === 0 && Math.abs(x - other) < 3 && z > 6 && z < southPlot[1]),
            [],
        );
        const path = grid.route(pt(-63, -8), pt(-74, 27));
        expect(path.at(-1)).toEqual(pt(-74, 27));
        expect(path.some((q) => q.z === 12 && Math.abs(q.x - left - w / 2) < 2.5)).toBe(true);
    }
});

test("pedestrians wait for the rear of the tram and approaching traffic yields until the crossing clears", () => {
    const gate = crossingKeeper();
    const [left,,width]=rocketCrossings[0], x=left+width/2;
    gate.vehicles([], x);
    expect(gate.mayEnter(x, 6, x, 6.2, 0)).toBe(false);
    gate.pedestrians([], []);
    expect(gate.clearToMove(x, x+.2, 9.45, 10.56)).toBe(true);
    expect(gate.clearToMove(x+5.18, x+4.96, 15, 2.12)).toBe(false);
    gate.vehicles([], 0);
    expect(gate.mayEnter(x, 6, x, 6.2, 0)).toBe(true);
    gate.pedestrians([{ x, z: 14, level: 0 }], []);
    expect(gate.clearToMove(x+5.18, x+4.96, 15, 2.12)).toBe(false);
    gate.pedestrians([], []);
    expect(gate.clearToMove(x+5.18, x+4.96, 15, 2.12)).toBe(true);
});
