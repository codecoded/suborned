import * as T from "three";
import { loadLibrary } from "./library.js";
import { district } from "./district.js";
import { population, squad } from "./life.js";
import { levels, walkable } from "./streets.js";
import { cameraRig } from "./camera.js";

const $ = (s) => document.querySelector(s),
    canvas = $("#city"),
    msg = $("#readout");
let noticeUntil = 0;
function notice(text) {
    msg.textContent = text;
    noticeUntil = performance.now() + 3700;
}
function panel(open) {
    $("#options").hidden = !open;
    $("#fold").textContent = open ? "−" : "+";
    $("#fold").setAttribute("aria-expanded", open);
    $("#fold").setAttribute("aria-label", open ? "Collapse camera controls" : "Expand camera controls");
}
$("#fold").onclick = () => panel($("#options").hidden);
panel(innerWidth > 620);
function hud(show) {
    $("#hud").hidden = !show;
    $("#restore").hidden = show;
}
$("#restore").onclick = () => hud(true);
$("#keys").onclick = () => {
    const card = $("#keycard");
    card.hidden = !card.hidden;
    $("#keys").setAttribute("aria-expanded", !card.hidden);
};

async function main() {
    const renderer = new T.WebGLRenderer({
        canvas,
        antialias: true,
        alpha: false,
        powerPreference: "high-performance",
        stencil: false,
    });
    renderer.setPixelRatio(Math.min(devicePixelRatio || 1, 1));
    renderer.outputColorSpace = T.SRGBColorSpace;
    renderer.shadowMap.enabled = true;
    renderer.shadowMap.type = T.PCFShadowMap;
    renderer.shadowMap.autoUpdate = false;
    const scene = new T.Scene();
    scene.background = new T.Color(0xc8ddd9);
    scene.fog = new T.FogExp2(0xc5d7cf, 0.0064);
    scene.add(new T.HemisphereLight(0xf2f5e9, 0x81988b, 1.68));
    const sun = new T.DirectionalLight(0xffeacd, 2.13);
    sun.position.set(-32, 63, 32);
    sun.target.position.set(0, 0, -2);
    sun.castShadow = true;
    sun.shadow.mapSize.set(2048, 2048);
    Object.assign(sun.shadow.camera, { left: -61, right: 61, top: 49, bottom: -49, near: 1, far: 159 });
    sun.shadow.bias = -0.00028;
    sun.shadow.normalBias = 0.026;
    scene.add(sun, sun.target);
    const lib = await loadLibrary(),
        world = district(scene, lib),
        team = squad(scene, lib),
        crowd = population(scene, lib);
    const goalMark = new T.Mesh(
        new T.RingGeometry(0.52, 0.59, 36),
        new T.MeshBasicMaterial({ color: 0x375e54, side: T.DoubleSide }),
    );
    goalMark.rotation.x = -Math.PI / 2;
    goalMark.visible = false;
    scene.add(goalMark);
    const rig = cameraRig(
        team,
        (id) => {
            team.stage(id);
            team.step(0);
            goalMark.visible = false;
        },
        (n) => {
            crowd.density = n;
        },
        refreshSelection,
        notice,
    );
    const resize = () => {
        const w = canvas.clientWidth || 1,
            h = canvas.clientHeight || 1;
        renderer.setSize(w, h, false);
        rig.resize(w, h);
    };
    new ResizeObserver(resize).observe(canvas);
    resize();
    let paused = false,
        simTime = 0,
        seenRelay = "";
    function refreshSelection() {
        for (const b of document.querySelectorAll("[data-id]"))
            b.setAttribute("aria-pressed", !!(team.selected & (1 << +b.dataset.id)));
        $("#all").setAttribute("aria-pressed", team.selected === 15);
        $("#follow-agent").textContent = "Active agent · " + team.agents[team.activeIndex].name;
    }
    function select(id, add = false) {
        team.select(id, add);
        refreshSelection();
    }
    refreshSelection();
    $("#all").onclick = () => select(-1);
    $("#center").onclick = rig.frame;
    document.querySelectorAll("[data-id]").forEach((b) => {
        b.onclick = (e) => select(+b.dataset.id, e.shiftKey);
        b.ondblclick = () => {
            select(+b.dataset.id);
            rig.setFollow("agent");
            rig.frame();
        };
    });
    $("#pause").onclick = () => {
        paused = !paused;
        $("#pause").setAttribute("aria-pressed", paused);
        $("#pause").textContent = paused ? "Resume city motion" : "Pause city motion";
    };
    const relayButton = document.createElement("button");
    relayButton.className = "wide";
    relayButton.id = "relay";
    relayButton.textContent = "Ask Jamie to pass a message";
    $("#more").append(relayButton);
    relayButton.onclick = () => {
        if (crowd.request()) notice("Jamie is finding Angela at the flower barrow.");
    };
    const pointer = new T.Vector2(),
        ray = new T.Raycaster(),
        chest = new T.Vector3(),
        hit = new T.Vector3(),
        origin = new T.Vector3(),
        direction = new T.Vector3(),
        projected = new T.Vector3(),
        occRay = new T.Ray();
    const upperFloors = world.picks.slice(1);
    const metrics = {
        fps: 0,
        p95: 0,
        calls: 0,
        triangles: 0,
        visibleCell: 0,
        visiblePeople: 0,
        geometries: 0,
        textures: 0,
        programs: 0,
        width: 0,
        height: 0,
    };
    function visible(actor, cam) {
        chest.set(actor.x, actor.y + 1.1, actor.z);
        projected.copy(chest).project(cam);
        if (Math.abs(projected.x) > 1 || Math.abs(projected.y) > 1 || projected.z < -1 || projected.z > 1)
            return false;
        origin.copy(cam.position);
        if (cam.isOrthographicCamera) {
            direction.set(0, 0, -1).applyQuaternion(cam.quaternion);
            origin.copy(chest).addScaledVector(direction, -120);
        } else direction.subVectors(chest, origin).normalize();
        const reach = origin.distanceTo(chest) - 0.22;
        occRay.set(origin, direction);
        for (const b of world.boxes) if (occRay.intersectBox(b, hit) && origin.distanceTo(hit) < reach) return false;
        for (const m of upperFloors) {
            if (Math.abs(direction.y) < 0.001) continue;
            const d = (m.position.y - origin.y) / direction.y;
            if (d <= 0.05 || d >= reach) continue;
            occRay.at(d, hit);
            const p = m.geometry.parameters;
            if (Math.abs(hit.x - m.position.x) < p.width / 2 && Math.abs(hit.z - m.position.z) < p.height / 2)
                return false;
        }
        return true;
    }
    function setRay(x, y) {
        const r = canvas.getBoundingClientRect();
        pointer.set(((x - r.left) / r.width) * 2 - 1, 1 - ((y - r.top) / r.height) * 2);
        ray.setFromCamera(pointer, rig.camera);
    }
    function click(x, y, add) {
        setRay(x, y);
        let best = -1,
            score = Infinity;
        for (let i = 0; i < 4; i++) {
            const a = team.agents[i];
            if (!visible(a, rig.camera)) continue;
            chest.set(a.x, a.y + 0.95, a.z);
            const d = ray.ray.distanceToPoint(chest);
            if (d < 0.48 && d < score) {
                score = d;
                best = i;
            }
        }
        if (best >= 0) {
            select(best, add);
            return;
        }
        const jamie = crowd.people[0];
        chest.set(jamie.x, jamie.y + 1.05, jamie.z);
        if (team.selected & 2 && ray.ray.distanceToPoint(chest) < 0.5 && visible(jamie, rig.camera)) {
            if (crowd.request()) notice("Jamie is finding Angela.");
            return;
        }
        const surface = ray.intersectObjects(world.picks, false)[0],
            wall = ray.intersectObjects(world.blockers, false)[0];
        if (!surface || (wall && wall.distance < surface.distance - 0.08)) {
            notice("Choose an open pavement or landing.");
            return;
        }
        const l = surface.object.userData.level,
            p = surface.point;
        if (!walkable(p.x, p.z, l) || !team.order({ x: p.x, z: p.z, level: l })) {
            notice("No clear route to that point.");
            return;
        }
        goalMark.position.set(p.x, levels[l] + 0.1, p.z);
        goalMark.visible = true;
        notice(
            paused
                ? "Order queued. Resume city motion to move."
                : team.selected === 15
                  ? "Cell moving."
                  : "Order received.",
        );
    }
    const pointers = new Map();
    let gesture = null,
        pin = null,
        pairStart = null;
    function pair() {
        const [a, b] = [...pointers.values()];
        return {
            x: (a.x + b.x) / 2,
            y: (a.y + b.y) / 2,
            d: Math.hypot(a.x - b.x, a.y - b.y),
            a: Math.atan2(b.y - a.y, b.x - a.x),
        };
    }
    canvas.oncontextmenu = (e) => e.preventDefault();
    canvas.addEventListener("pointerdown", (e) => {
        canvas.focus({ preventScroll: true });
        canvas.setPointerCapture(e.pointerId);
        pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (pointers.size === 1)
            gesture = {
                x: e.clientX,
                y: e.clientY,
                lastX: e.clientX,
                lastY: e.clientY,
                drag: false,
                orbit: e.button === 2 || e.altKey,
                button: e.button,
            };
        else if (pointers.size === 2) {
            pin = pair();
            pairStart = pin;
            if (gesture) gesture.drag = true;
        }
    });
    canvas.addEventListener("pointermove", (e) => {
        if (!pointers.has(e.pointerId)) return;
        pointers.set(e.pointerId, { x: e.clientX, y: e.clientY });
        if (pointers.size === 2 && pin) {
            const p = pair();
            if (rig.s.follow === "free") rig.pan(p.x - pin.x, p.y - pin.y);
            else {
                // Moving a single finger of a pinch shifts the midpoint as well.
                const shiftX = p.x - pairStart.x, shiftY = p.y - pairStart.y;
                const stretch = (p.d - pairStart.d) / 2;
                const arc = Math.sin((p.a - pairStart.a) / 2) * pairStart.d;
                if (Math.hypot(shiftX, shiftY) > Math.max(8, 1.7 * Math.hypot(stretch, arc))) rig.pan(shiftX, shiftY);
            }
            rig.zoom(pin.d / Math.max(p.d, 1));
            const twist = Math.atan2(Math.sin(p.a - pin.a), Math.cos(p.a - pin.a));
            if (Math.abs(twist) > 0.001) rig.orbit((twist * 180) / Math.PI);
            pin = p;
            return;
        }
        if (!gesture || pointers.size !== 1) return;
        const dx = e.clientX - gesture.lastX,
            dy = e.clientY - gesture.lastY;
        if (Math.hypot(e.clientX - gesture.x, e.clientY - gesture.y) > 4) gesture.drag = true;
        if (gesture.drag) {
            canvas.classList.add("grab");
            if (gesture.orbit) rig.orbit(-dx * 0.32, dy * 0.21);
            else rig.pan(dx, dy);
        }
        gesture.lastX = e.clientX;
        gesture.lastY = e.clientY;
    });
    function release(e, cancel) {
        if (!pointers.has(e.pointerId)) return;
        if (!cancel && gesture && !gesture.drag && !gesture.afterPinch && !gesture.orbit && gesture.button === 0 && pointers.size === 1)
            click(e.clientX, e.clientY, e.shiftKey);
        pointers.delete(e.pointerId);
        pin = null;
        if (pointers.size === 1 && gesture) {
            const a = pointers.values().next().value;
            gesture.x = gesture.lastX = a.x;
            gesture.y = gesture.lastY = a.y;
            gesture.drag = false;
            gesture.afterPinch = true;
        } else if (!pointers.size) {
            gesture = null;
            canvas.classList.remove("grab");
        }
    }
    canvas.addEventListener("pointerup", (e) => release(e, false));
    canvas.addEventListener("pointercancel", (e) => release(e, true));
    // Safari sends a cumulative trackpad gesture. Touchscreens already arrive
    // as a pair of pointers, and Chromium reports trackpad pinch as Ctrl+wheel.
    let lastScale = null;
    canvas.addEventListener("gesturestart", (e) => {
        e.preventDefault();
        lastScale = 1;
    }, { passive: false });
    canvas.addEventListener("gesturechange", (e) => {
        e.preventDefault();
        if (lastScale !== null && e.scale > 0) {
            if (pointers.size < 2) rig.zoom(lastScale / e.scale);
            lastScale = e.scale;
        }
    }, { passive: false });
    canvas.addEventListener("gestureend", (e) => {
        e.preventDefault();
        lastScale = null;
    }, { passive: false });
    canvas.addEventListener(
        "wheel",
        (e) => {
            e.preventDefault();
            if (e.ctrlKey && lastScale !== null) return;
            const unit = e.deltaMode === 1 ? 16 : e.deltaMode === 2 ? canvas.clientHeight : 1;
            const delta = T.MathUtils.clamp(e.deltaY * unit, -160, 160);
            rig.zoom(Math.exp(delta * (e.ctrlKey ? 0.01 : 0.0016)));
        },
        { passive: false },
    );
    window.addEventListener("keydown", (e) => {
        if (e.metaKey || e.ctrlKey || e.altKey || e.target.matches("input,select,textarea")) return;
        const k = e.key.toLowerCase();
        const digit = /^[0-4]$/.test(k) ? k : /^Digit([0-4])$/.exec(e.code)?.[1];
        if (digit !== undefined) select(+digit - 1, e.shiftKey);
        else if (k === "f") rig.frame();
        else if (k === "c" && !e.repeat) rig.cycleFollow();
        else if (k === "l") rig.lock();
        else if (k === "q" || k === "e") {
            if (!e.repeat) rig.orbit(k === "q" ? -90 : 90);
        } else if (k === "h") hud($("#hud").hidden);
        else if (["arrowleft", "arrowright", "arrowup", "arrowdown"].includes(k)) {
            e.preventDefault();
            rig.pan(
                k === "arrowleft" ? 36 : k === "arrowright" ? -36 : 0,
                k === "arrowup" ? 36 : k === "arrowdown" ? -36 : 0,
            );
        }
    });
    const times = new Float32Array(300),
        sorted = new Float32Array(300);
    let samples = 0,
        cursor = 0,
        stamp = 0,
        last = 0;
    function telemetry(now) {
        let total = 0;
        for (let i = 0; i < samples; i++) {
            sorted[i] = times[i];
            total += times[i];
        }
        sorted.subarray(0, samples).sort();
        metrics.fps = samples ? (1000 * samples) / total : 0;
        metrics.p95 = sorted[Math.max(0, Math.ceil(samples * 0.95) - 1)];
        metrics.calls = renderer.info.render.calls;
        metrics.triangles = renderer.info.render.triangles;
        metrics.visiblePeople = crowd.visible;
        metrics.visibleCell = team.agents.reduce((v, a) => v + Number(visible(a, rig.camera)), 0);
        metrics.geometries = renderer.info.memory.geometries;
        metrics.textures = renderer.info.memory.textures;
        metrics.programs = renderer.info.programs.length;
        metrics.width = canvas.width;
        metrics.height = canvas.height;
        $("#fps").textContent = Math.round(metrics.fps) + " fps";
        $("#p95").textContent = metrics.p95.toFixed(1) + " ms p95";
        $("#draws").textContent = metrics.calls + " draws";
        $("#tris").textContent = (metrics.triangles / 1000).toFixed(0) + "k tris";
        $("#sight").textContent = metrics.visibleCell + "/4 in sight";
        $("#metrics").title =
            crowd.density +
            " residents · " +
            canvas.width +
            " × " +
            canvas.height +
            " pixels · p95 over the latest " +
            samples +
            " frames";
        if (now > noticeUntil) msg.textContent = "";
    }
    window.__THREE_PERF = metrics;
    document.addEventListener("visibilitychange", () => {
        last = 0;
        samples = 0;
        cursor = 0;
    });
    renderer.shadowMap.needsUpdate = true;
    function animate(now) {
        const interval = last ? now - last : 0;
        last = now;
        if (interval > 0 && !document.hidden) {
            times[cursor] = interval;
            cursor = (cursor + 1) % times.length;
            samples = Math.min(samples + 1, times.length);
        }
        const dt = paused ? 0 : Math.min(interval * 0.001, 0.09);
        simTime += dt;
        team.step(dt);
        rig.follow(Math.min(interval * 0.001, 0.1));
        world.update(simTime);
        crowd.update(simTime, dt, rig.camera, team.agents);
        if (crowd.message !== seenRelay) {
            seenRelay = crowd.message;
            if (seenRelay) notice(seenRelay);
        }
        renderer.render(scene, rig.camera);
        if (now - stamp >= 1000 && samples) {
            telemetry(now);
            stamp = now;
        }
    }
    window.__COURT_STUDY = {
        snapshot: () => ({
            camera: rig.snapshot(),
            cell: team.agents.map((a) => ({
                role: a.name,
                x: a.x,
                y: a.y,
                z: a.z,
                level: a.level,
                route: a.path.length,
            })),
            selection: team.selected,
            time: simTime,
            paused,
            residents: crowd.density,
            relay: crowd.message,
        }),
        screen(x, y, z) {
            projected.set(x, y, z).project(rig.camera);
            const r = canvas.getBoundingClientRect();
            return { x: r.left + ((projected.x + 1) * r.width) / 2, y: r.top + ((1 - projected.y) * r.height) / 2 };
        },
    };
    scene.updateMatrixWorld(true);
    animate(performance.now());
    renderer.setAnimationLoop(animate);
    $("#loading").hidden = true;
    canvas.addEventListener("webglcontextlost", (e) => {
        e.preventDefault();
        $("#loading").textContent = "The graphics context was lost. Reload to reopen Parcel Court.";
        $("#loading").hidden = false;
        renderer.setAnimationLoop(null);
    });
}
main().catch((error) => {
    console.error(error);
    $("#loading").textContent = "Could not open Parcel Court. " + (error?.message || String(error));
});
