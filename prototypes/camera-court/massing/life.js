import * as T from "three";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";
import { gardenErrand, gardenProps } from "./garden-life.js";
import { screened } from "./sight.js";
import { heights, shaft, floorHeight } from "./plan.js";
import { roundBlock, cyl, hoop, sleeve, glass, paint } from "./kit.js";
import { stationPromenades } from "./rail-precincts.js";
import { skytrainCars } from "./skytrain-model.js";
import { crossingKeeper } from "./crossing.js";

function coloured(parts) {
    const items = parts.map(([shape, x, y, z, col]) => {
        const g = shape.index ? shape.toNonIndexed() : shape;
        if (g !== shape) shape.dispose();
        g.deleteAttribute("uv");
        g.translate(x, y, z);
        const c = new T.Color(col),
            arr = new Float32Array(g.attributes.position.count * 3);
        for (let i = 0; i < arr.length; i += 3) {
            arr[i] = c.r;
            arr[i + 1] = c.g;
            arr[i + 2] = c.b;
        }
        g.setAttribute("color", new T.BufferAttribute(arr, 3));
        return g;
    });
    const all = mergeGeometries(items);
    items.forEach((g) => g.dispose());
    return all;
}
function circuit(points) {
    const edges = [];
    let length = 0;
    for (let i = 0; i < points.length; i++) {
        const a = points[i],
            b = points[(i + 1) % points.length],
            d = Math.hypot(b.x - a.x, b.z - a.z);
        if (d < 0.01) continue;
        edges.push({ a, b, dx: (b.x - a.x) / d, dz: (b.z - a.z) / d, start: length });
        length += d;
    }
    function sample(distance, out) {
        const progress = distance % length;
        let lo = 0,
            hi = edges.length;
        while (lo + 1 < hi) {
            const m = (lo + hi) >> 1;
            if (edges[m].start <= progress) lo = m;
            else hi = m;
        }
        const edge = edges[lo],
            t = progress - edge.start;
        out.x = edge.a.x + edge.dx * t;
        out.z = edge.a.z + edge.dz * t;
        out.heading = Math.atan2(edge.dx, edge.dz);
    }
    return { sample, length };
}
function walkers(grid) {
    const loops = [
        [
            [-70, -16],
            [-64, -5],
            [-35, -8],
            [-35, -21],
            [-49, -20],
        ],
        [
            [-53, -12],
            [-36, -14],
            [-19, -14],
            [-11, -3],
            [4, 1],
            [-17, 1],
            [-40, 1],
        ],
        [
            [-12, -28],
            [12, -28],
            [14, -7],
            [4, -1],
            [-12, -3],
        ],
        [
            [-92, 1],
            [-92, -24],
            [-41, -24],
            [-41, 1],
        ],
        [
            [-40, -24],
            [-55, -24],
            [-63, -24],
            [-79, -24],
        ],
        [
            [-40, 1],
            [-40, -37],
            [13, -37],
            [13, 1],
        ],
        [
            [-70, 2],
            [-70, 20],
            [-79, 27],
            [-66, 26],
            [-48, 21],
            [-62, 26],
            [-62, 35],
            [-53, 39],
            [-34, 38],
            [-34, 23],
            [-42, 19],
            [-42, 2],
        ],
        [
            [-85, -37],
            [-28, -41],
            [-19, -44],
            [-42, -37],
            [-40, 25],
            [-53, 28],
            [-83, 25],
            [-85, 6],
        ],
        [
            [-74, 10],
            [-74, 23],
            [-66, 25],
            [-33, 25],
            [-33, 10],
            [-45, 10],
        ],
        [
            [9, -24],
            [30, -24],
            [45, -26],
            [60, -20],
            [80, -21],
            [92, -25],
            [100, -22],
            [100, -17],
            [89, -18],
            [83, -20],
            [55, -19],
            [40, -21],
        ],
        [
            [39, -19],
            [48, -5],
            [56, -8],
            [59, -16],
            [71, -21],
            [84, -21],
            [73, -18],
            [50, -18],
        ],
        [
            [44, -9],
            [55, -12],
            [77, -15],
            [90, -15],
            [71, -15],
            [70, -7],
            [55, -8],
        ],
        [
            [12, -21],
            [14, -8],
            [44, -8],
            [47, -5],
            [44, -8],
            [13, -8],
            [13, -31],
        ],
        ...stationPromenades.map((r) => r.path),
    ];
    const levels = [0, 0, 0, 1, 1, 2, 0, 2, 1, 0, 0, 1, 2, ...stationPromenades.map(() => 0)];
    const counts = [14, 13, 12, 10, 6, 12, 8, 8, 3, 8, 7, 5, 4, ...stationPromenades.map((r) => r.count)];
    const residents = [];
    loops.forEach((points, i) => {
        const level = levels[i],
            nodes = points.map(([x, z]) => grid.nearby(x, z, level));
        const path = [];
        for (let j = 0; j < nodes.length; j++) {
            const run = grid.route(nodes[j], nodes[(j + 1) % nodes.length]);
            if (!run || run.some((v) => v.level !== level)) throw Error("Promenade has no continuous walk on " + level);
            path.push(nodes[j], ...run);
        }
        const route = circuit(path);
        for (let j = 0; j < counts[i]; j++)
            residents.push({
                route,
                level,
                y: heights[level],
                d: (route.length * (j + 0.28)) / counts[i],
                speed: 0.88 + ((j * 7 + i) % 9) * 0.06,
                scale: 0.9 + ((i + j * 3) % 7) * 0.027,
                phase: j * 2.16,
                heading: 0,
                x: 0,
                z: 0,
            });
    });
    return residents;
}
function roundCircuit(points) {
    const pts = points.map(([x, z]) => new T.Vector3(x, 0, z)),
        curved = [];
    for (let i = 0; i < pts.length; i++) {
        const a = pts[(i + pts.length - 1) % pts.length],
            b = pts[i],
            c = pts[(i + 1) % pts.length];
        const entry = b.clone().add(a.clone().sub(b).normalize().multiplyScalar(3.1));
        const exit = b.clone().add(c.clone().sub(b).normalize().multiplyScalar(3.1));
        curved.push(...new T.QuadraticBezierCurve3(entry, b, exit).getPoints(6));
    }
    return circuit(curved);
}
export function populate(scene, grid, cell) {
    const errand = gardenErrand(grid);
    const citizens = walkers(grid),
        count = citizens.length + cell.commuters.length + 4 + errand.workers.length;
    const mat = new T.MeshLambertMaterial({ vertexColors: true });
    const plain = new T.MeshStandardMaterial({ color: 0xb6b7a8, roughness: 0.36, metalness: 0.36 });
    const glazing = glass();
    const shape = new T.Object3D(),
        col = new T.Color();
    const pool = (g, m, n, order = 0) => {
        const mesh = new T.InstancedMesh(g, m, n);
        mesh.instanceMatrix.setUsage(T.DynamicDrawUsage);
        mesh.frustumCulled = false;
        mesh.renderOrder = order;
        scene.add(mesh);
        return mesh;
    };
    function place(mesh, i, x, y, z, yaw = 0, scale = 1, tilt = 0) {
        shape.position.set(x, y, z);
        shape.rotation.set(0, yaw, 0);
        shape.rotateX(tilt);
        shape.scale.setScalar(scale);
        shape.updateMatrix();
        mesh.setMatrixAt(i, shape.matrix);
    }
    const body = coloured([
        [cyl(0.21, 0.24, 0.6, 8).scale(1, 0.97, 0.73), 0, 1.04, 0, 0xe3e2ce],
        [cyl(0.23, 0.185, 0.21, 8).scale(1, 1, 0.75), 0, 1.37, 0, 0xe3e2ce],
        [new T.SphereGeometry(0.143, 10, 8).scale(0.9, 1.2, 0.88), 0, 1.62, 0, 0xf1d5b6],
        [cyl(0.14, 0.15, 0.065, 9), 0, 1.747, -0.012, 0x56534b],
    ]);
    const leg = coloured([
        [roundBlock(0.135, 0.64, 0.16, 0.052), 0, -0.29, 0, 0x59605b],
        [roundBlock(0.147, 0.12, 0.255, 0.04), 0, -0.58, 0.039, 0x434d4b],
    ]);
    const arm = coloured([
        [roundBlock(0.13, 0.46, 0.14, 0.052), 0, -0.17, 0, 0xdad9c5],
        [cyl(0.066, 0.058, 0.14, 8), 0, -0.43, 0, 0xe9ccac],
    ]);
    const bodies = pool(body, mat, count),
        legs = pool(leg, mat, count * 2),
        arms = pool(arm, mat, count * 2);
    const shadowMat = new T.MeshBasicMaterial({ color: 0x445454, transparent: true, opacity: 0.22, depthWrite: false });
    const shades = pool(new T.CircleGeometry(0.34, 12).rotateX(-Math.PI / 2).scale(0.88, 1, 1.19), shadowMat, count);
    const hmat = new T.MeshBasicMaterial({
        depthFunc: T.GreaterDepth,
        depthWrite: false,
        transparent: true,
        opacity: 0.92,
        polygonOffset: true,
        polygonOffsetFactor: -3,
        polygonOffsetUnits: -3,
    });
    const hidden = [pool(body, hmat, 4, 8), pool(leg, hmat, 8, 8), pool(arm, hmat, 8, 8)];
    const rings = pool(new T.RingGeometry(0.42, 0.49, 32).rotateX(-Math.PI / 2), new T.MeshBasicMaterial(), 4, 2);
    const uniforms = [0x278779, 0xbb6e46, 0x68799e, 0x9a8249],
        residents = [0x8b958d, 0xc1aba0, 0x919c9c, 0xb7b4a7, 0xa6aba1, 0x9e9896];
    for (let i = 0; i < count; i++) {
        col.set(i < 4 ? uniforms[i] : residents[i % residents.length]);
        bodies.setColorAt(i, col);
        for (let j = 0; j < 2; j++) arms.setColorAt(i * 2 + j, col);
        if (i < 4) {
            col.set(i < 1 ? 0xffcc70 : 0x92e5ce);
            hidden[0].setColorAt(i, col);
            for (const mesh of hidden.slice(1)) for (let j = 0; j < 2; j++) mesh.setColorAt(i * 2 + j, col);
        }
    }
    const mask = [false, false, false, false];
    const zero = new T.Matrix4().makeScale(0, 0, 0);
    function person(i, a, scale, moving) {
        const angle = a.heading,
            s = Math.sin(a.phase) * 0.42 * (moving ? 1 : 0);
        const c = Math.cos(angle),
            sn = Math.sin(angle),
            y = a.y + 0.025;
        function pose(m, h, index, x, yy, z, rx = 0) {
            place(m, index, x, yy, z, angle, scale, rx);
            if (i < 4) h.setMatrixAt(index, mask[i] ? shape.matrix : zero);
        }
        pose(bodies, hidden[0], i, a.x, y, a.z);
        for (let j = 0; j < 2; j++) {
            const sign = j === 0 ? -1 : 1;
            const joint = (offset) => sign * offset * scale;
            pose(legs, hidden[1], i * 2 + j, a.x + c * joint(0.09), y + scale * 0.67, a.z - sn * joint(0.09), sign * s);
            pose(
                arms,
                hidden[2],
                i * 2 + j,
                a.x + c * joint(0.225),
                y + scale * 1.36,
                a.z - sn * joint(0.225),
                -sign * s,
            );
        }
        place(shades, i, a.x, y - 0.009, a.z, angle, scale);
        if (i < 4) {
            place(rings, i, a.x, y + 0.018, a.z, 0, cell.selected === i ? 1.2 : 1);
            rings.setColorAt(i, col.set(cell.selected < 0 || cell.selected === i ? 0xf4ba54 : 0x6c9b93));
        }
    }
    const rides = cell.cars.length,
        radius = 1.39;
    const portals = cell.cars.flatMap((c, i) => c.site.stops.map((level) => ({ carIndex: i, level })));
    const panelCount = rides + portals.length;
    const cabinBase = pool(
        coloured([
            [cyl(radius, radius - 0.09, 0.17, 28), 0, -0.045, 0, 0xc5c6b4],
            [hoop(radius, 0.047), 0, 0.07, 0, 0xb89b70],
            [cyl(radius, radius, 0.13, 28), 0, 2.36, 0, 0xc6c5b3],
            [hoop(radius, 0.05), 0, 2.26, 0, 0xb49975],
        ]),
        mat,
        rides,
    );
    const cabinWalls = pool(sleeve(radius, 2.24), glazing, rides, 3),
        doorL = pool(sleeve(radius + 0.025, 2.22, 0, 0.68), glazing, panelCount, 4),
        doorR = pool(sleeve(radius + 0.025, 2.22, -0.68, 0.68), glazing, panelCount, 4);
    const doorEdges = pool(cyl(0.026, 0.026, 2.25, 8), plain, panelCount * 2);
    const vehicle = coloured([
        [roundBlock(1.8, 0.64, 4.2, 0.6), 0, 0.58, 0, 0xf2e4d3],
        [roundBlock(1.5, 0.52, 2.15, 0.62), 0, 1.09, -0.15, paint.glazing],
        [roundBlock(1.26, 0.083, 1.55, 0.5), 0, 1.39, -0.15, paint.cap],
    ]);
    const routes = [
        roundCircuit([
            [-29, 15],
            [-93, 15],
            [-93, -39],
            [-29, -39],
        ]),
        roundCircuit([
            [-24, 15],
            [25, 15],
            [25, -56],
            [-24, -56],
        ]),
        roundCircuit([
            [19, 16],
            [112.8, 16],
            [112.8, -111],
            [19, -111],
        ]),
    ];
    const cars = pool(vehicle, mat, 15);
    const enamel = [0xccdfda, 0xf9f1de, 0xe8a58e, 0xbdd5db, 0xffedce];
    for (let i = 0; i < cars.count; i++) cars.setColorAt(i, col.set(enamel[i % enamel.length]));
    const vehicles = Array.from({ length: 15 }, (_, i) => ({
        r: routes[i % 3],
        d: (0.17 + Math.floor(i / 3) / 5) * routes[i % 3].length,
        speed: 5.85 + (i % 3) * 0.55,
    }));
    const tram = pool(
        coloured([
            [roundBlock(2.2, 1.53, 10.5, 0.95), 0, 1, 0, paint.cap],
            [roundBlock(2.22, 0.27, 10.52, 0.95), 0, 0.76, 0, 0xb66e5d],
            [roundBlock(2.12, 0.75, 9.85, 0.92), 0, 2.03, 0, paint.glazing],
            [roundBlock(2.19, 0.28, 10.12, 0.85), 0, 2.47, 0, paint.metal],
        ]),
        mat,
        2,
    );
    const updateGarden = gardenProps(errand, { pool, coloured, mat, place });
    const updateTrains = skytrainCars(cell.trains, { pool, place, mat, coloured });
    const crossings = crossingKeeper(),
        next = {};
    for (const a of citizens) a.route.sample(a.d, a);
    for (const v of vehicles) v.r.sample(v.d, v);
    const tramCentre = (time) => 0.29 + 84 * Math.sin(0.059 * time - 0.92);
    let tramTime = 0;
    function step(dt) {
        for (const a of citizens) {
            const d = a.d + dt * a.speed;
            a.route.sample(d, next);
            const moving = crossings.mayEnter(a.x, a.z, next.x, next.z, a.level);
            if (moving) {
                a.d = d;
                a.phase += dt * a.speed * 6.5;
                a.x = next.x;
                a.z = next.z;
                a.heading = next.heading;
            }
            a.y = floorHeight(a.x, a.z, a.level);
            a.walking = moving;
        }
        errand.tick(dt);
        crossings.pedestrians(cell.agents, citizens);
        for (const v of vehicles) {
            // Spacing on the circuit also holds the cars behind a yielding driver.
            let travel = v.speed * dt;
            for (const lead of vehicles)
                if (lead !== v && lead.r === v.r) {
                    const gap = (lead.d - v.d + v.r.length) % v.r.length;
                    travel = Math.min(travel, Math.max(0, gap - 5.45));
                }
            v.r.sample(v.d + travel, next);
            if (crossings.clearToMove(v.x, next.x, v.z, 2.12, next.z)) {
                v.d = (v.d + travel) % v.r.length;
                v.x = next.x;
                v.z = next.z;
                v.heading = next.heading;
            }
        }
        if (crossings.clearToMove(tramCentre(tramTime), tramCentre(tramTime + dt), 9.45, 10.56)) tramTime += dt;
        crossings.vehicles(vehicles, tramCentre(tramTime));
    }
    function draw(camera) {
        cell.agents.forEach(
            (a, i) => (mask[i] = (a.trainTrip && a.trainTrip.phase !== "waiting") || screened(camera.position, a)),
        );
        for (let i = 0; i < 4; i++) person(i, cell.agents[i], 1, cell.agents[i].walking);
        citizens.forEach((a, i) => person(i + 4, a, a.scale, a.walking));
        cell.commuters.forEach((a, i) => person(citizens.length + 4 + i, a, a.scale, a.walking));
        errand.workers.forEach((a, i) => person(count - errand.workers.length + i, a, a.scale, a.walking));
        updateGarden();
        cell.cars.forEach((c, i) => {
            const s = shaft(c.site),
                y = c.y;
            place(cabinBase, i, s.x, y, s.z);
            place(cabinWalls, i, s.x, y + 1.19, s.z, c.site.yaw);
            const angle = c.door * 0.72;
            place(doorL, i, s.x, y + 1.18, s.z, c.site.yaw + angle);
            place(doorR, i, s.x, y + 1.18, s.z, c.site.yaw - angle);
            for (const [j, a] of [
                [0, c.site.yaw + angle],
                [1, c.site.yaw - angle],
            ])
                place(doorEdges, i * 2 + j, s.x + Math.sin(a) * radius, y + 1.18, s.z + Math.cos(a) * radius);
        });
        portals.forEach(({ carIndex, level }, j) => {
            const c = cell.cars[carIndex],
                s = shaft(c.site),
                y = heights[level],
                i = rides + j;
            const angle = (Math.abs(c.y - y) < 0.015 ? c.door : 0) * 0.72,
                scale = s.r / (radius + 0.025);
            for (const [mesh, a, edge] of [
                [doorL, c.site.yaw + angle, 0],
                [doorR, c.site.yaw - angle, 1],
            ]) {
                shape.position.set(s.x, y + 1.26, s.z);
                shape.rotation.set(0, a, 0);
                shape.scale.set(scale, 1.08, scale);
                shape.updateMatrix();
                mesh.setMatrixAt(i, shape.matrix);
                place(doorEdges, i * 2 + edge, s.x + Math.sin(a) * s.r, y + 1.27, s.z + Math.cos(a) * s.r);
            }
        });
        vehicles.forEach((v, i) => place(cars, i, v.x, -0.14, v.z, v.heading));
        const centre = tramCentre(tramTime);
        for (let i = 0; i < 2; i++) place(tram, i, centre + (i - 0.5) * 10.58, -0.14, 9.45, Math.PI / 2);
        updateTrains(camera);
        for (const m of [
            bodies,
            legs,
            arms,
            shades,
            ...hidden,
            rings,
            cabinBase,
            cabinWalls,
            doorL,
            doorR,
            doorEdges,
            cars,
            tram,
        ])
            m.instanceMatrix.needsUpdate = true;
        rings.instanceColor.needsUpdate = true;
    }
    step(0);
    return {
        step,
        draw,
        mayEnter: crossings.mayEnter,
        errand,
        citizens: count - 4,
        roadCars: vehicles.length,
    };
}
