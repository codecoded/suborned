import * as T from "three";
import { rollingStock } from "./skytrain-stock.js";
import { carriagePitch } from "./skytrain-route.js";

export function skytrainCars(trains, { pool, place, mat }) {
    const stock = rollingStock();
    const windowMat = new T.MeshStandardMaterial({
        color: 0x69809a,
        transparent: true,
        opacity: 0.34,
        roughness: 0.16,
        metalness: 0.35,
        depthWrite: false,
    });
    const pools = {};
    for (const [name, size] of Object.entries({
        stripe: 3,
        car: 3,
        nose: 2,
        door: 6,
        joint: 2,
        farCar: 3,
        farNose: 2,
        windows: 3,
        windshield: 2,
    }))
        pools[name] = pool(
            stock[name],
            name === "windows" || name === "windshield" ? windowMat : mat,
            trains.length * size,
        );
    const { stripe, car, nose, door, joint, farCar, farNose, windows, windshield } = pools;
    const colors = trains.map((t) => new T.Color(t.line.color ?? "#ba4236"));
    const poses = [{}, {}, {}],
        frustum = new T.Frustum(),
        proj = new T.Matrix4(),
        bounds = new T.Sphere(new T.Vector3(), 14);
    return function update(camera) {
        if (!camera) return;
        frustum.setFromProjectionMatrix(proj.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse));
        let near = 0,
            far = 0;
        trains.forEach((t, ti) => {
            bounds.center.set(t.x, t.line.height + 1, t.z);
            if (!frustum.intersectsSphere(bounds)) return;
            const detailed = bounds.center.distanceToSquared(camera.position) < 155 * 155;
            const i = detailed ? near++ : far++;
            if (detailed) for (let j = 0; j < 3; j++) stripe.setColorAt(i * 3 + j, colors[ti]);
            for (let j = 0; j < 3; j++) {
                const q = t.line.pose(t.distance + (1 - j) * carriagePitch, poses[j]),
                    floor = t.line.height;
                if (!detailed) {
                    place(farCar, i * 3 + j, q.x, floor, q.z, q.heading);
                    if (j !== 1)
                        place(farNose, i * 2 + Number(j === 2), q.x, floor, q.z, q.heading + (j === 2 ? Math.PI : 0));
                    continue;
                }
                place(car, i * 3 + j, q.x, floor, q.z, q.heading);
                place(windows, i * 3 + j, q.x, floor, q.z, q.heading);
                place(stripe, i * 3 + j, q.x, floor, q.z, q.heading);
                for (let n = 0; n < 2; n++) {
                    const along = (n * 2 - 1) * (0.4 + t.door * 0.81);
                    place(
                        door,
                        (i * 3 + j) * 2 + n,
                        q.x + q.dx * along - q.dz * 1.54,
                        floor,
                        q.z + q.dz * along + q.dx * 1.54,
                        q.heading,
                    );
                }
                if (j !== 1)
                    for (const part of [nose, windshield])
                        place(part, i * 2 + Number(j === 2), q.x, floor, q.z, q.heading + (j === 2 ? Math.PI : 0));
                if (j) {
                    const a = poses[j - 1];
                    place(
                        joint,
                        i * 2 + j - 1,
                        (a.x + q.x) / 2,
                        floor,
                        (a.z + q.z) / 2,
                        Math.atan2(a.x - q.x, a.z - q.z),
                    );
                }
            }
        });
        windows.count = car.count = stripe.count = near * 3;
        door.count = near * 6;
        windshield.count = nose.count = joint.count = near * 2;
        farCar.count = far * 3;
        farNose.count = far * 2;
        if (near) stripe.instanceColor.needsUpdate = true;
        for (const m of Object.values(pools)) {
            m.visible = m.count > 0;
            if (m.visible) m.instanceMatrix.needsUpdate = true;
        }
    };
}
