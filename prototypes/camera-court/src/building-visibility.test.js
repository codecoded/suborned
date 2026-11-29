import { expect, test } from "bun:test";
import * as T from "three";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";
import { buildingVisibility } from "./building-visibility.js";

function camera(ortho = false) {
    const c = ortho ? new T.OrthographicCamera(-8, 8, 5, -5, .1, 160) : new T.PerspectiveCamera(52, 1.6, .1, 160);
    c.position.set(0, 6, 15);
    c.lookAt(0, 1, 0);
    c.updateMatrixWorld();
    return c;
}
for (const ortho of [false, true]) {
    test((ortho ? "orthographic" : "perspective") + " removes a whole foreground building from a shared batch", () => {
        const city = buildingVisibility(), cam = camera(ortho), geom = new T.BoxGeometry(3, 6, 2).toNonIndexed();
        const owners = [-8, 0, 8].map(x => {
            const b = city.create("bay");
            city.part(b, geom, new T.Matrix4().makeTranslation(x, 3, 6), true);
            return b;
        });
        const pieces = [-8, 0, 8].map(x => geom.clone().translate(x, 3, 6));
        const mesh = new T.Mesh(mergeGeometries(pieces));
        city.batch(mesh, pieces, owners);
        const sign = new T.Mesh(new T.PlaneGeometry(1, 1)); sign.position.set(0, 3, 5);
        city.standalone(owners[1], sign);
        const members = [{ x: 0, y: 0, z: 0 }];
        city.update(cam, members, 0);
        expect(owners.map(o => o.hidden)).toEqual([false, true, false]);
        expect(sign.visible).toBe(false);
        const n = geom.attributes.position.count;
        expect(mesh.geometry.drawRange.count).toBe(n * 2);
        const drawn = mesh.geometry.index.array.slice(0, n * 2);
        expect([...drawn].every(i => i < n || i >= 2 * n)).toBe(true);
        members[0].z = 12;
        city.update(cam, members, 1200);
        expect(sign.visible).toBe(false);
        city.update(cam, members, 1700);
        expect(sign.visible).toBe(true);
        expect(mesh.geometry.drawRange.count).toBe(n * 3);
        expect(mesh.geometry.index).toBeNull();
    });
}

test("an intact landing carries an operative while a street-level obstruction clears", () => {
    const city = buildingVisibility(), cam = camera();
    const deck = city.create("deck", 3);
    const g = new T.BoxGeometry(6, .7, 4);
    city.part(deck, g, new T.Matrix4().makeTranslation(0, 2.9, 6), true);
    const ground = {x:0, y:0, z:0}, upper = {x:1, y:3, z:6};
    city.update(cam, [ground], 0);
    expect(deck.hidden).toBe(true);
    city.update(cam, [ground, upper], 100);
    expect(deck.hidden).toBe(false);
});

test("a building hidden from the camera still blocks the physical line between two people", () => {
    const city = buildingVisibility(), cam = camera();
    const wall = city.create("shop");
    city.part(wall, new T.BoxGeometry(4, 6, 2), new T.Matrix4().makeTranslation(0, 3, 6), true);
    city.update(cam, [{x:0, y:0, z:0}], 0);
    const ray = new T.Raycaster(new T.Vector3(0,1,11), new T.Vector3(0,0,-1), 0, 10);
    expect(wall.hidden).toBe(true);
    expect(city.blocksRay(ray)).toBe(false);
    expect(city.blocksRay(ray, true)).toBe(true);
    ray.far = 3;
    expect(city.blocksRay(ray, true)).toBe(false);
});
