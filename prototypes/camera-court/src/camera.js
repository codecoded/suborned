import * as T from "three";
import { levels, sites } from "./streets.js";

const DEG = Math.PI / 180,
    clamp = T.MathUtils.clamp;
export const presets = {
    squad: { pitch: 42, distance: 35, fov: 50, lift: 0, projection: "ortho" },
    street: { pitch: 22.05, distance: 14.5, fov: 52, lift: 0, projection: "perspective" },
    skyline: { pitch: 21, distance: 23, fov: 60, lift: 14, projection: "perspective" },
};
const limits = {
    pitch: [12, 72],
    yaw: [-180, 180],
    distance: [8, 64],
    fov: [30, 72],
    lift: [0, 18],
    density: [24, 192],
};
const $ = (s) => document.querySelector(s);
const followModes = ["free", "cell", "agent"];
export function cameraRig(team, onStage, onDensity, onSelection, notice) {
    const perspective = new T.PerspectiveCamera(52, 1, 0.15, 320),
        ortho = new T.OrthographicCamera(-20, 20, 20, -20, 0.1, 400);
    const s = { ...presets.street, yaw: 22, site: "court", density: 112, locked: true, follow: "cell" },
        aim = new T.Vector3(),
        subject = new T.Vector3(),
        target = new T.Vector3(),
        axis = new T.Vector3(),
        eye = new T.Vector3();
    let active = perspective,
        w = 1,
        h = 1,
        lastProjection = "",
        remembered = null;
    function apply() {
        const radians = s.yaw * DEG,
            p = s.pitch * DEG,
            angle = (s.pitch - s.lift) * DEG;
        active = s.projection === "ortho" ? ortho : perspective;
        const aspect = w / h,
            key = [s.projection, s.fov, s.distance, aspect].join("|");
        if (lastProjection !== key) {
            perspective.aspect = aspect;
            perspective.fov = s.fov;
            perspective.updateProjectionMatrix();
            const half = s.distance * 0.34;
            ortho.left = -half * aspect;
            ortho.right = half * aspect;
            ortho.top = half;
            ortho.bottom = -half;
            ortho.updateProjectionMatrix();
            lastProjection = key;
        }
        axis.set(Math.sin(radians), 0, Math.cos(radians));
        const d = active === ortho ? s.distance + 24 : s.distance;
        eye.copy(aim).addScaledVector(axis, Math.cos(p) * d);
        eye.y += Math.sin(p) * d;
        active.position.copy(eye);
        target.copy(eye).addScaledVector(axis, -Math.cos(angle));
        target.y -= Math.sin(angle);
        active.lookAt(target);
        active.updateMatrixWorld();
    }
    function resize(width, height) {
        w = width;
        h = height;
        apply();
    }
    function stage(id) {
        if (!sites[id]) return;
        s.site = id;
        const site = sites[id];
        aim.set(site.x, levels[site.level] + 1.05, site.z);
        onStage(id);
        apply();
    }
    function focusPoint() {
        const mask = s.follow === "cell" ? 15 : s.follow === "agent" ? 1 << team.activeIndex : team.selected;
        subject.set(0, 0, 0);
        let count = 0;
        for (let i = 0; i < team.agents.length; i++) {
            if (!(mask & (1 << i))) continue;
            const a = team.agents[i];
            subject.x += a.x;
            subject.y += a.y;
            subject.z += a.z;
            count++;
        }
        subject.divideScalar(count);
        subject.y += 1.05;
        return subject;
    }
    function frame() {
        aim.copy(focusPoint());
        apply();
    }
    function follow(dt) {
        if (s.follow === "free" || dt <= 0) return;
        const delta = focusPoint().sub(aim);
        if (delta.lengthSq() < 1e-10) return;
        delta.multiplyScalar(-Math.expm1(-8 * dt));
        aim.add(delta);
        active.position.add(delta);
        active.updateMatrixWorld();
    }
    function setFollow(mode) {
        s.follow = mode;
        $("#follow").value = mode;
    }
    function cycleFollow() {
        setFollow(followModes[(followModes.indexOf(s.follow) + 1) % followModes.length]);
    }
    function pan(dx, dy) {
        if (!dx && !dy) return;
        if (s.follow !== "free") setFollow("free");
        const a = s.yaw * DEG,
            m = (s.distance / h) * (s.projection === "ortho" ? 0.82 : 1.04);
        aim.x -= dx * Math.cos(a) * m + (dy * Math.sin(a) * m) / Math.max(0.3, Math.sin(s.pitch * DEG));
        aim.z += dx * Math.sin(a) * m - (dy * Math.cos(a) * m) / Math.max(0.3, Math.sin(s.pitch * DEG));
        aim.x = clamp(aim.x, -63, 63);
        aim.z = clamp(aim.z, -42, 42);
        apply();
    }
    function orbit(turn, tilt = 0) {
        const pitch = s.locked ? s.pitch : clamp(s.pitch + tilt, ...limits.pitch);
        if (!turn && pitch === s.pitch) return;
        s.yaw = T.MathUtils.euclideanModulo(s.yaw + turn + 180, 360) - 180;
        s.pitch = pitch;
        apply();
        sync();
    }
    function zoom(factor) {
        const d = clamp(s.distance * factor, ...limits.distance);
        if (d === s.distance) return;
        s.distance = d;
        apply();
        sync();
    }
    function snapshot() {
        const view = { ...s, px: +aim.x.toFixed(2), py: +aim.y.toFixed(2), pz: +aim.z.toFixed(2) };
        if (s.follow === "agent") {
            view.agent = team.agents[team.activeIndex].name;
            view.selection = team.selected;
        }
        return view;
    }
    function restore(obj) {
        if (!obj || typeof obj !== "object") return false;
        for (const [key, [min, max]] of Object.entries(limits)) {
            const v = Number(obj[key]);
            if (Number.isFinite(v)) s[key] = clamp(v, min, max);
        }
        s.density = Math.round(s.density);
        s.projection = obj.projection === "ortho" ? "ortho" : "perspective";
        s.locked = obj.locked === true || obj.locked === "1";
        setFollow(followModes.includes(obj.follow) ? obj.follow : "free");
        if (s.follow === "agent") {
            const i = team.agents.findIndex((a) => a.name.toLowerCase() === String(obj.agent).toLowerCase());
            if (i >= 0) {
                team.restoreSelection(i, Number(obj.selection));
                onSelection();
            }
        }
        stage(sites[obj.site] ? obj.site : "court");
        onDensity(s.density);
        for (const [field, property, min, max] of [
            ["px", "x", -63, 63],
            ["py", "y", 0.2, 26],
            ["pz", "z", -42, 42],
        ]) {
            if (obj[field] !== undefined && Number.isFinite(Number(obj[field])))
                aim[property] = clamp(Number(obj[field]), min, max);
        }
        apply();
        sync();
        return true;
    }
    function lock() {
        s.locked = !s.locked;
        sync();
        notice(s.locked ? "Tilt held while turning." : "Drag vertically while turning to change the tilt.");
    }
    function sync() {
        for (const key of Object.keys(limits)) {
            const el = $("#" + key);
            el.value = s[key];
            el.disabled = key === "fov" && s.projection === "ortho";
            const unit = key === "density" ? "" : key === "distance" ? " m" : "°";
            $("#" + key + "Val").textContent =
                (key === "distance" ? Math.round(s[key] * 2) / 2 : Math.round(s[key])) + unit;
        }
        $("#projection").value = s.projection;
        $("#site").value = s.site;
        $("#lock").setAttribute("aria-pressed", s.locked);
        document.querySelectorAll("[data-preset]").forEach((b) => {
            const lens = presets[b.dataset.preset];
            const matchesLens = s.pitch === lens.pitch && s.lift === lens.lift
                && s.fov === lens.fov && s.projection === lens.projection;
            b.setAttribute("aria-pressed", matchesLens);
            b.classList.toggle("active", matchesLens);
        });
        $("#recall").disabled = !remembered;
    }
    for (const key of Object.keys(limits))
        $("#" + key).addEventListener("input", (e) => {
            s[key] = +e.target.value;
            if (key === "density") onDensity(s.density);
            apply();
            sync();
        });
    $("#projection").onchange = (e) => {
        s.projection = e.target.value;
        apply();
        sync();
    };
    document.querySelectorAll("[data-preset]").forEach(
        (b) =>
            (b.onclick = () => {
                Object.assign(s, presets[b.dataset.preset]);
                apply();
                sync();
            }),
    );
    $("#site").onchange = (e) => {
        stage(e.target.value);
        sync();
    };
    $("#follow").onchange = (e) => setFollow(e.target.value);
    $("#lock").onclick = lock;
    $("#save").onclick = () => {
        remembered = snapshot();
        try {
            localStorage.setItem("suborned-camera-v1", JSON.stringify(remembered));
        } catch {}
        sync();
        notice("View saved. Recall restores this angle and position.");
    };
    $("#recall").onclick = () => {
        if (remembered) restore(remembered);
    };
    $("#copy").onclick = async () => {
        const values = snapshot(),
            params = new URLSearchParams();
        for (const [k, v] of Object.entries(values))
            params.set(k, k === "locked" ? (v ? "1" : "0") : typeof v === "number" ? String(+v.toFixed(2)) : v);
        const url = new URL(location.href);
        url.hash = params.toString();
        try {
            await navigator.clipboard.writeText(url.href);
            notice("View link copied.");
        } catch {
            const f = $("#fallback");
            f.value = url.href;
            f.hidden = false;
            f.focus();
            f.select();
            notice("Copy the selected view link.");
        }
    };
    try {
        remembered = JSON.parse(localStorage.getItem("suborned-camera-v1") || "null");
    } catch {}
    function openViewLink() {
        const hash = new URLSearchParams(location.hash.slice(1));
        return hash.has("pitch") && restore(Object.fromEntries(hash));
    }
    window.addEventListener("hashchange", openViewLink);
    if (!openViewLink()) {
        stage("court");
        setFollow("cell");
        frame();
        sync();
    }
    return {
        get camera() {
            return active;
        },
        s,
        aim,
        apply,
        frame,
        follow,
        setFollow,
        cycleFollow,
        resize,
        pan,
        orbit,
        zoom,
        lock,
        snapshot,
        restore,
    };
}
