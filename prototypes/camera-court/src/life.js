import * as T from "three";
import { levels, route, nearby, sites, walkable } from "./streets.js";

const outfits = ["d2m", "d4", "cafe_w2", "d5c", "d6", "el1", "cafe_w5", "d4b"];
export const roles = ["Scout", "Fixer", "Tech", "Enforcer"];
const tint = [0x44cfc6, 0xf4c46f, 0x9cb3ee, 0xef886e];
const scratch = new T.Object3D(),
    center = new T.Vector3();
const view = new T.Matrix4(),
    frustum = new T.Frustum();
const loops = [
    [
        [-11, 6],
        [-11, 14],
        [10, 14],
        [10, 7],
    ],
    [
        [-19, 12],
        [-19, 18],
        [-5, 18],
        [6, 15],
        [12, 10],
        [-4, 11],
    ],
    [
        [-25, 6],
        [-25, 16],
        [-19, 16],
        [-19, 6],
        [12, 6],
    ],
    [
        [-40, -5],
        [-12, -5],
        [12, -5],
        [25, -5],
        [25, -3],
        [-40, -3],
    ],
    [
        [-41, 6],
        [-18, 6],
        [2, 7],
        [28, 7],
        [34, 9],
        [14, 10],
        [-28, 9],
    ],
    [
        [-10, 4],
        [-10, -5],
        [-1, -5],
        [5, -3],
        [7, 5],
        [-2, 6],
    ],
    [
        [13, 13],
        [30, 13],
        [30, 17],
        [13, 17],
    ],
    [
        [-34, 17],
        [-24, 17],
        [-24, 8],
        [-34, 8],
    ],
    [
        [15, -4],
        [22, -4],
        [22, 5],
        [15, 5],
    ],
    [
        [17, -12],
        [17, 14],
        [19, 14],
        [19, -12],
    ],
    [
        [-23, -15],
        [14, -15],
        [14, -14],
        [-23, -14],
    ],
];
function circuit(stops, level) {
    const path = [];
    for (let j = 0; j < stops.length; j++) {
        const a = stops[j],
            b = stops[(j + 1) % stops.length];
        const from = { x: a[0], z: a[1], level },
            to = { x: b[0], z: b[1], level };
        const leg = route(from, to);
        if (!leg) continue;
        path.push(...leg);
    }
    const spans = [];
    let distance = 0;
    for (let j = 0; j < path.length; j++) {
        const a = path[j],
            b = path[(j + 1) % path.length],
            d = Math.hypot(a.x - b.x, a.z - b.z);
        if (d < 0.001) continue;
        spans.push({ a, b, start: distance, end: distance + d, yaw: Math.atan2(b.x - a.x, b.z - a.z) });
        distance += d;
    }
    return { spans, distance, level };
}
function followCircuit(actor, t) {
    const c = actor.circuit,
        d = (actor.phase * c.distance + t * actor.speed) % c.distance;
    let lo = 0,
        hi = c.spans.length - 1;
    while (lo < hi) {
        const mid = (lo + hi) >> 1;
        if (c.spans[mid].end <= d) lo = mid + 1;
        else hi = mid;
    }
    const s = c.spans[lo],
        f = (d - s.start) / (s.end - s.start);
    actor.x = s.a.x + (s.b.x - s.a.x) * f;
    actor.z = s.a.z + (s.b.z - s.a.z) * f;
    actor.yaw = s.yaw;
    actor.y = levels[c.level];
    actor.level = c.level;
}
export function walk(actor, dt, speed) {
    let left = dt * speed,
        moved = false;
    while (left > 0 && actor.path && actor.path.length) {
        const p = actor.path[0],
            dy = levels[p.level] - actor.y,
            dx = p.x - actor.x,
            dz = p.z - actor.z,
            d = Math.hypot(dx, dy, dz);
        if (d < 0.001) {
            actor.level = p.level;
            actor.path.shift();
            continue;
        }
        const f = Math.min(1, left / d);
        actor.x += dx * f;
        actor.z += dz * f;
        actor.y += dy * f;
        if (Math.abs(dx) + Math.abs(dz) > 0.001) actor.yaw = Math.atan2(dx, dz);
        left -= f * d;
        moved = true;
        if (f === 1) {
            actor.level = p.level;
            actor.path.shift();
        }
    }
    return moved;
}
function captureCrowdMaterial(images) {
    const mat = new T.MeshLambertMaterial({ map: images.wardrobe });
    mat.onBeforeCompile = (shader) => {
        shader.uniforms.poseMap = { value: images.poses };
        shader.vertexShader =
            "attribute vec2 poseLookup; attribute float poseFrame; uniform sampler2D poseMap;\n" +
            shader.vertexShader;
        const uv =
            "vec2 skinUV=vec2(poseLookup.x,(floor(poseLookup.y*64.+.5)*47.+.5+poseFrame)/" +
            images.poses.image.height +
            ".);";
        shader.vertexShader = shader.vertexShader
            .replace(
                "#include <beginnormal_vertex>",
                uv + "\nvec3 objectNormal=normalize(texture2D(poseMap,skinUV+vec2(0.,.5)).rgb*2.-1.);",
            )
            .replace(
                "#include <begin_vertex>",
                "vec3 transformed=vec3(-1.05,-.04,-.95)+texture2D(poseMap,skinUV).rgb*vec3(2.10,2.15,1.90);",
            );
    };
    return mat;
}
function groundShadow() {
    const map = document.createElement("canvas");
    map.width = map.height = 48;
    const ctx = map.getContext("2d");
    const gradient = ctx.createRadialGradient(24, 24, 1, 24, 24, 23);
    gradient.addColorStop(0, "rgba(42,46,42,.53)");
    gradient.addColorStop(0.55, "rgba(48,50,43,.28)");
    gradient.addColorStop(1, "rgba(47,49,43,0)");
    ctx.fillStyle = gradient;
    ctx.fillRect(0, 0, 48, 48);
    return new T.MeshBasicMaterial({
        map: new T.CanvasTexture(map),
        transparent: true,
        depthWrite: false,
        polygonOffset: true,
        polygonOffsetFactor: -1,
    });
}
export function population(scene, lib) {
    const capacity = 192,
        mat = captureCrowdMaterial(lib.images),
        batches = [],
        people = [],
        counts = new Uint16Array(outfits.length);
    const paths = loops
        .map((stops, i) => circuit(stops, i === 9 ? 1 : i === 10 ? 2 : 0))
        .filter((c) => c.distance > 0);
    for (let i = 0; i < outfits.length; i++) {
        const geo = lib.meshes[outfits[i]].clone();
        geo.setAttribute("poseLookup", geo.getAttribute("uv1"));
        const frames = new T.InstancedBufferAttribute(new Float32Array(capacity), 1).setUsage(T.DynamicDrawUsage);
        geo.setAttribute("poseFrame", frames);
        const mesh = new T.InstancedMesh(geo, mat, capacity);
        mesh.frustumCulled = false;
        mesh.instanceMatrix.setUsage(T.DynamicDrawUsage);
        scene.add(mesh);
        batches.push(mesh);
    }
    const circle = new T.PlaneGeometry(1, 1);
    circle.rotateX(-Math.PI / 2);
    const shadows = new T.InstancedMesh(circle, groundShadow(), capacity + 4);
    shadows.frustumCulled = false;
    shadows.instanceMatrix.setUsage(T.DynamicDrawUsage);
    scene.add(shadows);
    for (let i = 0; i < capacity; i++) {
        const c = paths[(i * 7 + Math.floor(i / 13)) % paths.length];
        people.push({
            x: 0,
            y: 0,
            z: 0,
            level: 0,
            yaw: 0,
            path: [],
            circuit: c,
            phase: (i * 0.6180339 + 0.09) % 1,
            speed: 0.86 + (i % 8) * 0.085,
            outfit: i % 8,
            size: 0.92 + (i % 7) * 0.025,
        });
    }
    const posts = [
        [-2, 14],
        [-7, 15],
        [8, 12],
    ];
    const names = ["Jamie", "Angela", "Gustav"];
    for (let i = 0; i < 3; i++) {
        Object.assign(people[i], { x: posts[i][0], z: posts[i][1], yaw: 2.61 - i * 1.45, name: names[i] });
    }
    let density = 112,
        stage = -1,
        message = "",
        visible = 0;
    const relayTargets = [
        [-6, 15],
        [7, 12],
        [10, -3],
    ];
    function request() {
        if (stage >= 0 || people.slice(0,3).some(a => a.down)) return false;
        for (let i = 0; i < 3; i++) {
            people[i].x = posts[i][0];
            people[i].z = posts[i][1];
            people[i].y = 0;
            people[i].level = 0;
            people[i].path = [];
        }
        stage = 0;
        next();
        return true;
    }
    function next() {
        const actor = people[stage],
            dest = relayTargets[stage];
        actor.path = route(actor, { x: dest[0], z: dest[1], level: 0 }) || [];
        message = [
            "Jamie is finding Angela.",
            "Angela is taking the request to Gustav.",
            "Gustav is on his way to the tram stop.",
        ][stage];
    }
    function update(t, dt, camera, agents) {
        view.multiplyMatrices(camera.projectionMatrix, camera.matrixWorldInverse);
        frustum.setFromProjectionMatrix(view);
        counts.fill(0);
        visible = 0;
        let shadowCount = 0;
        function shade(a) {
            scratch.position.set(a.x + 0.08, a.y + 0.075, a.z + 0.045);
            scratch.rotation.set(0, a.yaw, 0);
            scratch.scale.set(0.87, 1, 1.05);
            scratch.updateMatrix();
            shadows.setMatrixAt(shadowCount++, scratch.matrix);
        }
        for (let i = 0; i < density; i++) {
            const a = people[i];
            let moving = true;
            if (a.down || a.kind === "rival") moving = false;
            else if (i >= 3) {
                const startled = t < a.fleeUntil;
                if (t < a.freezeUntil) { a.clockOffset = (a.clockOffset || 0) - dt; moving = false; }
                else if (startled) a.clockOffset = (a.clockOffset || 0) + dt * 1.6;
                followCircuit(a, t + (a.clockOffset || 0));
            } else {
                moving = walk(a, dt, 1.65);
                if (stage === i && !a.path.length && dt > 0) {
                    if (++stage === 3) {
                        stage = -1;
                        message = "Gustav reached the tram stop.";
                    } else next();
                }
            }
            if (stage === i && a.down) {
                stage = -1;
                message = "The message stopped here.";
            }
            center.set(a.x, a.y + 0.9, a.z);
            let seen = true;
            for (const p of frustum.planes)
                if (p.distanceToPoint(center) < -1.3) {
                    seen = false;
                    break;
                }
            if (!seen) continue;
            const b = batches[a.outfit],
                k = counts[a.outfit]++;
            visible++;
            scratch.position.set(a.x, a.y + 0.055, a.z);
            scratch.rotation.set(0, a.yaw, 0);
            if (a.down) scratch.rotateX(-Math.PI * 0.49);
            scratch.scale.setScalar(a.size);
            scratch.updateMatrix();
            b.setMatrixAt(k, scratch.matrix);
            b.geometry.attributes.poseFrame.setX(
                k,
                moving ? ((t * a.speed * 0.7 + a.phase) % 1) * 16 : 17 + ((t * 0.13 + a.phase) % 1) * 12,
            );
            shade(a);
        }
        for (const a of agents) shade(a);
        shadows.count = shadowCount;
        shadows.instanceMatrix.needsUpdate = true;
        for (let i = 0; i < batches.length; i++) {
            const b = batches[i];
            b.count = counts[i];
            b.visible = counts[i] > 0;
            b.geometry.attributes.poseFrame.needsUpdate = true;
            b.instanceMatrix.needsUpdate = true;
        }
    }
    return {
        people,
        startle(origin, radius, time, delay) {
            for (let i = 5; i < density; i++) {
                const p = people[i];
                if (!p.down && !(time < p.fleeUntil) && Math.hypot(p.x-origin.x,p.y-origin.y,p.z-origin.z) < radius) {
                    p.freezeUntil = time + delay;
                    p.fleeUntil = p.freezeUntil + 4;
                }
            }
        },
        resetFight() {
            for (const p of people) {
                p.down = false; p.clockOffset = 0; p.freezeUntil = p.fleeUntil = -Infinity;
            }
        },
        update,
        request,
        get visible() {
            return visible;
        },
        get stage() {
            return stage;
        },
        get message() {
            return message;
        },
        get density() {
            return density;
        },
        set density(n) {
            density = Math.max(24, Math.min(capacity, n));
        },
    };
}
export function squad(scene, lib) {
    const agents = [],
        formation = [
            [-1, -1],
            [1, -1],
            [-1, 1],
            [1, 1],
        ];
    for (let i = 0; i < 4; i++) {
        const name = roles[i].toLowerCase(),
            model = lib.models[name],
            body = model.scene;
        const mixer = new T.AnimationMixer(body);
        const get = (key) => {
            const clip = model.animations.find((a) => a.name.toLowerCase().endsWith(key));
            return clip ? mixer.clipAction(clip) : null;
        };
        const idle = get("idle"),
            move = get("walk");
        idle?.play();
        mixer.update(i * 0.21);
        scene.add(body);
        const ring = new T.Mesh(
            new T.RingGeometry(0.45, 0.49, 40),
            new T.MeshBasicMaterial({ color: tint[i], side: T.DoubleSide }),
        );
        ring.rotation.x = -Math.PI / 2;
        scene.add(ring);
        const a = {
            name: roles[i],
            x: 0,
            y: 0,
            z: 0,
            level: 0,
            yaw: 0.4 + i * 0.65,
            body,
            mixer,
            idle,
            move,
            ring,
            path: [],
            moving: false,
        };
        agents.push(a);
    }
    let selected = 15, activeIndex = 1;
    function select(i, add = false) {
        if (i < 0) {
            selected = 15;
            return;
        }
        const bit = 1 << i;
        selected = add ? (selected ^ bit) || selected : bit;
        if (selected & bit) activeIndex = i;
        else if (!(selected & (1 << activeIndex))) activeIndex = agents.findIndex((_, j) => selected & (1 << j));
    }
    function stage(site) {
        const p = sites[site];
        for (let i = 0; i < 4; i++) {
            const [dx, dz] = formation[i];
            const q = nearby(p.x + dx, p.z + dz, p.level);
            Object.assign(agents[i], { x: q.x, z: q.z, y: levels[q.level], level: q.level, path: [] });
        }
    }
    function order(goal) {
        const jobs = [];
        const group = (selected & (selected - 1)) !== 0,
            claim = new Set();
        for (let i = 0; i < 4; i++)
            if ((selected & (1 << i)) && !agents[i].down) {
                const [dx, dz] = group ? formation[i] : [0, 0];
                let candidate = nearby(goal.x + dx, goal.z + dz, goal.level);
                if (!candidate) return false;
                let key = candidate.x + "," + candidate.z;
                if (claim.has(key)) {
                    const alternatives = [
                        [1, 0],
                        [-1, 0],
                        [0, 1],
                        [0, -1],
                    ];
                    const choice = alternatives
                        .map(([x, z]) => ({ x: candidate.x + x, z: candidate.z + z, level: goal.level }))
                        .find((q) => walkable(q.x, q.z, q.level) && !claim.has(q.x + "," + q.z));
                    if (!choice) return false;
                    candidate = choice;
                    key = choice.x + "," + choice.z;
                }
                const path = route(agents[i], candidate);
                if (!path) return false;
                claim.add(key);
                jobs.push([i, path]);
            }
        for (const [i, path] of jobs) agents[i].path = path;
        return jobs.length > 0;
    }
    function step(dt) {
        for (let i = 0; i < 4; i++) {
            const a = agents[i],
                m = !a.down && walk(a, dt, 3.4);
            if (m !== a.moving && dt > 0) {
                const next = m ? a.move : a.idle,
                    old = m ? a.idle : a.move;
                old?.fadeOut(0.16);
                next?.reset().fadeIn(0.16).play();
                a.moving = m;
            }
            a.mixer.update(dt);
            a.body.position.set(a.x, a.y + 0.06, a.z);
            a.body.rotation.set(0, a.yaw, 0, "YXZ");
            if (a.down) a.body.rotateX(-Math.PI * 0.49);
            a.ring.position.set(a.x, a.y + 0.096, a.z);
            a.ring.visible = !!(selected & (1 << i));
        }
    }
    stage("court");
    step(0);
    return {
        agents,
        select,
        stage,
        order,
        step,
        get activeIndex() {
            return activeIndex;
        },
        restoreSelection(i, mask) {
            const valid = Number.isInteger(mask) && mask > 0 && mask <= 15 && (mask & (1 << i));
            selected = valid ? mask : 1 << i;
            activeIndex = i;
        },
        get selected() {
            return selected;
        },
    };
}
