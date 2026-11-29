import * as T from "three";
import { levels, sites } from "./streets.js";

const DEG = Math.PI / 180,
    clamp = T.MathUtils.clamp;
export const presets = {
    squad: { pitch: 42, yaw: 27, distance: 35, fov: 50, lift: 0, projection: "ortho" },
    street: { pitch: 34, yaw: 22, distance: 25, fov: 52, lift: 8, projection: "perspective" },
    skyline: { pitch: 21, yaw: 22, distance: 23, fov: 60, lift: 14, projection: "perspective" },
};
const limits = {
    pitch: [12, 72],
    yaw: [-180, 180],
    distance: [12, 64],
    fov: [30, 72],
    lift: [0, 18],
    density: [24, 192],
};
const $ = (s) => document.querySelector(s);
export function cameraRig(canvas, onStage, onDensity, notice) {
    const perspective = new T.PerspectiveCamera(52, 1, 0.15, 320),
        ortho = new T.OrthographicCamera(-20, 20, 20, -20, 0.1, 400);
    const s = { ...presets.street, site: "court", density: 112, locked: false },
        aim = new T.Vector3(),
        target = new T.Vector3(),
        axis = new T.Vector3(),
        eye = new T.Vector3();
    let active = perspective,
        w = 1,
        h = 1,
        lastProjection = "",
        preset = "street",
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
    function frame(agents) {
        aim.set(0, 0, 0);
        for (const a of agents) aim.add(target.set(a.x, a.y + 1.05, a.z));
        aim.divideScalar(agents.length);
        apply();
    }
    function pan(dx, dy) {
        const a = s.yaw * DEG,
            m = (s.distance / h) * (s.projection === "ortho" ? 0.82 : 1.04);
        aim.x -= dx * Math.cos(a) * m + (dy * Math.sin(a) * m) / Math.max(0.3, Math.sin(s.pitch * DEG));
        aim.z += dx * Math.sin(a) * m - (dy * Math.cos(a) * m) / Math.max(0.3, Math.sin(s.pitch * DEG));
        aim.x = clamp(aim.x, -63, 63);
        aim.z = clamp(aim.z, -42, 42);
        apply();
    }
    function orbit(dx, dy) {
        if (s.locked) return;
        s.yaw = T.MathUtils.euclideanModulo(s.yaw - dx * 0.32 + 180, 360) - 180;
        s.pitch = clamp(s.pitch + dy * 0.21, 12, 72);
        preset = "";
        apply();
        sync();
    }
    function zoom(factor) {
        if (s.locked) return;
        s.distance = clamp(s.distance * factor, 12, 64);
        preset = "";
        apply();
        sync();
    }
    function snapshot() {
        return { ...s, px: +aim.x.toFixed(2), py: +aim.y.toFixed(2), pz: +aim.z.toFixed(2) };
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
        preset = "";
        apply();
        sync();
        return true;
    }
    function lock() {
        s.locked = !s.locked;
        sync();
        notice(s.locked ? "Angle locked. Pan and give orders." : "Angle unlocked.");
    }
    function sync() {
        for (const key of Object.keys(limits)) {
            const el = $("#" + key);
            el.value = s[key];
            el.disabled = key !== "density" && (s.locked || (key === "fov" && s.projection === "ortho"));
            const unit = key === "density" ? "" : key === "distance" ? " m" : "°";
            $("#" + key + "Val").textContent =
                (key === "distance" ? Math.round(s[key] * 2) / 2 : Math.round(s[key])) + unit;
        }
        $("#projection").value = s.projection;
        $("#projection").disabled = s.locked;
        $("#site").value = s.site;
        $("#lock").textContent = s.locked ? "Unlock angle" : "Lock angle";
        $("#lock").setAttribute("aria-pressed", s.locked);
        document.querySelectorAll("[data-preset]").forEach((b) => {
            b.disabled = s.locked;
            b.setAttribute("aria-pressed", b.dataset.preset === preset);
            b.classList.toggle("active", b.dataset.preset === preset);
        });
        $("#recall").disabled = !remembered;
    }
    for (const key of Object.keys(limits))
        $("#" + key).addEventListener("input", (e) => {
            if (s.locked && key !== "density") return;
            s[key] = +e.target.value;
            if (key === "density") onDensity(s.density);
            else preset = "";
            apply();
            sync();
        });
    $("#projection").onchange = (e) => {
        if (s.locked) return;
        s.projection = e.target.value;
        preset = "";
        apply();
        sync();
    };
    document.querySelectorAll("[data-preset]").forEach(
        (b) =>
            (b.onclick = () => {
                if (s.locked) return;
                preset = b.dataset.preset;
                Object.assign(s, presets[preset]);
                apply();
                sync();
            }),
    );
    $("#site").onchange = (e) => {
        stage(e.target.value);
        sync();
    };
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
    const hash = new URLSearchParams(location.hash.slice(1));
    if (hash.has("pitch")) restore(Object.fromEntries(hash));
    else {
        stage("court");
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
        resize,
        pan,
        orbit,
        zoom,
        lock,
        snapshot,
        restore,
    };
}
