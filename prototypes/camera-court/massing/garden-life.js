import * as T from "three";
import { floorHeight } from "./plan.js";
import { gardenVase, tubeLine } from "./orbit-plan.js";
import { cyl, paint as p } from "./kit.js";

const foyer = { x: 40, z: -26, level: 0 },
    hatch = { x: 48, z: -5, level: 0 },
    potting = { x: 76, z: -24, level: 0 };
function worker(at, heading, scale) {
    return { ...at, y: floorHeight(at.x, at.z, 0), heading, scale, phase: 0, walking: false, path: [], step: 0 };
}
// The street paths are fixed between three physical counters. The workers continue when the cell leaves.
export function gardenErrand(grid) {
    const usher = worker(foyer, 1.05, 1),
        clerk = worker({ x: 48.7, z: -2.12, level: 0 }, Math.PI, 1.03),
        gardener = worker(potting, 0.1, 0.96);
    function route(a, b) {
        const path = grid.route(a, b);
        if (!path || path.some((p) => p.level !== 0)) throw Error("Orbit Gardens staff need a continuous street route");
        return path;
    }
    const vaseSide = { x: 38, z: -26, level: 0 };
    const toPost = route(foyer, hatch),
        toFoyer = route(hatch, foyer),
        toCinema = route(potting, vaseSide),
        toPlants = route(vaseSide, potting);
    let stage = "ready",
        elapsed = 0,
        deliveries = 0,
        capsule = 0,
        ambient = 0;
    function send(a, path) {
        a.path = path;
        a.step = 0;
    }
    function advance(a, dt) {
        a.walking = false;
        let remaining = 1.95 * dt;
        while (a.step < a.path.length && remaining > 0) {
            const p = a.path[a.step],
                dx = p.x - a.x,
                dz = p.z - a.z,
                d = Math.hypot(dx, dz);
            if (d < 0.0001) {
                a.step++;
                continue;
            }
            const travel = Math.min(remaining, d);
            a.x += (dx * travel) / d;
            a.z += (dz * travel) / d;
            a.y = floorHeight(a.x, a.z, 0);
            a.phase += travel * 6.3;
            a.heading = Math.atan2(dx, dz);
            a.walking = true;
            remaining -= travel;
            if (travel >= d) a.step++;
        }
        return a.step >= a.path.length;
    }
    function near(a, b) {
        return a.level === 0 && !a.ride && !a.trainTrip && Math.hypot(a.x - b.x, a.z - b.z) < 6.55;
    }
    function prompt(a) {
        if (near(a, usher) && stage === "ready") return "Ask the usher to dress the foyer";
        if (near(a, clerk)) return "Ask the post clerk about the garden";
        if (near(a, gardener)) return "Speak to the Palm House gardener";
        return "";
    }
    function speak(a) {
        if (near(a, usher) && stage === "ready") {
            stage = "toPost";
            send(usher, toPost);
            return "Usher · I’ll put a slip through. The Palm House lends us its flowers.";
        }
        if (near(a, clerk))
            return stage === "tube"
                ? "Clerk · There goes the flower slip. Watch the bend."
                : "Clerk · The Lyric borrows its flowers. I send the usher’s order through the tube.";
        if (near(a, gardener))
            return stage === "delivery"
                ? "Gardener · These are for the Lyric. Mind the stems."
                : stage === "foyer"
                  ? "Gardener · They’ll open in the warmth of the foyer."
                  : "Gardener · If the usher asks, I can spare a few stems for the foyer.";
        return "";
    }
    function tick(dt) {
        ambient = (ambient + dt * 0.13) % 1;
        const usherArrived = advance(usher, dt),
            gardenerArrived = advance(gardener, dt);
        if (stage === "toPost" && usherArrived) {
            stage = "tube";
            elapsed = 0;
        }
        if (stage === "tube") {
            elapsed += dt;
            capsule = Math.min(1, elapsed / 4.6);
            if (capsule === 1) {
                send(usher, toFoyer);
                send(gardener, toCinema);
                stage = "delivery";
            }
        } else capsule = ambient;
        if (stage === "delivery" && gardenerArrived && gardener.step >= gardener.path.length) {
            stage = "foyer";
            deliveries++;
            elapsed = 0;
            gardener.heading = Math.PI;
        } else if (stage === "foyer") {
            elapsed += dt;
            if (elapsed >= 17) {
                stage = "returning";
                send(gardener, toPlants);
            }
        } else if (stage === "returning" && gardenerArrived) stage = "ready";
    }
    return {
        workers: [usher, clerk, gardener],
        gardener,
        tick,
        prompt,
        speak,
        get stage() {
            return stage;
        },
        get deliveries() {
            return deliveries;
        },
        get capsule() {
            return capsule;
        },
    };
}
export function gardenProps(errand, { pool, coloured, mat, place }) {
    const capsule = pool(
        coloured([
            [cyl(0.135, 0.135, 0.52, 12), 0, 0, 0, p.cap],
            [cyl(0.147, 0.147, 0.18, 12), 0, 0, 0, 0xc56752],
            [cyl(0.142, 0.142, 0.06, 12), 0, 0.23, 0, p.brass],
        ]),
        mat,
        1,
    );
    const stems = [];
    for (let i = 0; i < 7; i++) {
        const a = i * 2.4,
            x = 0.26 * Math.cos(a),
            z = 0.23 * Math.sin(a),
            h = 0.47 + 0.2 * (i % 3);
        const stem = cyl(0.022, 0.029, h, 5);
        stem.rotateZ(-x * 0.85);
        stem.rotateX(z * 0.76);
        stems.push(
            [stem, x * 0.48, h * 0.47, z * 0.48, 0x567a59],
            [new T.IcosahedronGeometry(0.15 + (i % 2) * 0.04, 1), x, h, z, [0xf39989, 0xf1c27b, 0xe98786][i % 3]],
        );
    }
    const blooms = pool(coloured(stems), mat, 2);
    blooms.count = 0;
    const nodes = tubeLine.map((v) => new T.Vector3(...v)),
        lengths = nodes.slice(1).map((v, i) => v.distanceTo(nodes[i])),
        total = lengths.reduce((a, b) => a + b, 0),
        obj = new T.Object3D(),
        axis = new T.Vector3(0, 1, 0),
        direction = new T.Vector3();
    return () => {
        let d = errand.capsule * total,
            i = 0;
        while (i < lengths.length - 1 && d > lengths[i]) d -= lengths[i++];
        obj.position.lerpVectors(nodes[i], nodes[i + 1], d / lengths[i]);
        obj.quaternion.setFromUnitVectors(axis, direction.subVectors(nodes[i + 1], nodes[i]).normalize());
        obj.updateMatrix();
        capsule.setMatrixAt(0, obj.matrix);
        capsule.instanceMatrix.needsUpdate = true;
        let n = 0;
        if (errand.deliveries) place(blooms, n++, gardenVase.x, 1.72, gardenVase.z);
        if (errand.stage === "delivery") {
            const a = errand.gardener;
            place(
                blooms,
                n++,
                a.x + 0.26 * Math.cos(a.heading),
                a.y + 0.94,
                a.z - 0.26 * Math.sin(a.heading),
                a.heading,
                0.83,
            );
        }
        blooms.count = n;
        blooms.instanceMatrix.needsUpdate = true;
    };
}
