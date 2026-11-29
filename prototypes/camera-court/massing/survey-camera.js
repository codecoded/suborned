// A pavement drag translates the camera by the difference of two ray/plane hits.
// Near the horizon the finite street-scale fallback keeps a small drag controllable.
import * as T from "three";
import { regions } from "./rail-precincts.js";
import { lines } from "./city-rail.js";
const rail = lines.flatMap((l) => l.outline);
const xBounds = regions.flatMap((r) => [r.bounds[0], r.bounds[0] + r.bounds[2]]).concat(rail.map((p) => p[0]));
const zBounds = regions.flatMap((r) => [r.bounds[1], r.bounds[1] + r.bounds[3]]).concat(rail.map((p) => p[1]));
export const surveyBounds = [
    Math.min(...xBounds) - 15,
    Math.min(...zBounds) - 15,
    Math.max(...xBounds) + 15,
    Math.max(...zBounds) + 15,
];
const rad = Math.PI / 180;
export function surveyCamera(cam, view, aim, map, follow, viewport) {
    const ray = new T.Raycaster(),
        ndc = new T.Vector2(),
        a = new T.Vector3(),
        b = new T.Vector3(),
        delta = new T.Vector2();
    const velocity = new T.Vector2(),
        wanted = new T.Vector2();
    let flight = null,
        returnLens = null,
        restoring = null;
    function offset(dx, dz) {
        aim.x = T.MathUtils.clamp(aim.x + dx, surveyBounds[0], surveyBounds[2]);
        aim.z = T.MathUtils.clamp(aim.z + dz, surveyBounds[1], surveyBounds[3]);
    }
    function floorPoint(x, y, w, h, floor, out) {
        ndc.set((2 * x) / w - 1, 1 - (2 * y) / h);
        ray.setFromCamera(ndc, cam);
        const t = (floor - cam.position.y) / ray.ray.direction.y;
        if (t <= 0 || t > view.distance * 3.1 || !Number.isFinite(t)) return false;
        ray.ray.at(t, out);
        return true;
    }
    function headingDelta(dx, dy, g) {
        const theta = view.yaw * rad,
            depth = dy / Math.max(0.34, Math.sin(view.pitch * rad));
        return delta.set(
            -g * (dx * Math.cos(theta) + depth * Math.sin(theta)),
            g * (dx * Math.sin(theta) - depth * Math.cos(theta)),
        );
    }
    function cancel() {
        flight = null;
        restoring = null;
        velocity.set(0, 0);
    }
    function resume() {
        cancel();
        restoring = returnLens;
        returnLens = null;
    }
    function pan(dx, dy, x, y) {
        if (view.atlas || (!dx && !dy)) return;
        const { width: w, height: h, floor = aim.y - 1.12 } = viewport();
        cancel();
        follow(false);
        if (view.map) {
            map.pan(dx, dy);
            return;
        }
        if (Number.isFinite(x) && floorPoint(x - dx, y - dy, w, h, floor, a) && floorPoint(x, y, w, h, floor, b)) {
            offset(a.x - b.x, a.z - b.z);
            return;
        }
        const v = headingDelta(dx, dy, (2 * Math.tan((cam.fov * rad) / 2) * view.distance) / h);
        offset(v.x, v.y);
    }
    function look(place) {
        if (!returnLens) returnLens = { yaw: view.yaw, pitch: view.pitch, distance: view.distance };
        cancel();
        follow(false);
        const { focus, yaw, pitch, distance } = place;
        const turn = T.MathUtils.euclideanModulo(yaw - view.yaw + 180, 360) - 180;
        const traverse = Math.hypot(focus[0] - aim.x, focus[2] - aim.z);
        flight = {
            origin: aim.clone(),
            end: new T.Vector3(...focus),
            yaw: view.yaw,
            turn,
            pitch0: view.pitch,
            pitch,
            distance0: view.distance,
            distance,
            elapsed: 0,
            rise: T.MathUtils.clamp((traverse - 80) * 0.52, 0, 155),
            duration: viewport().reducedMotion ? 0.001 : T.MathUtils.clamp(0.33 + traverse / 340, 0.33, 1.4),
        };
    }
    function step(dt, keys) {
        if (view.atlas) return;
        const key = (a, b) => keys.has(a) || keys.has(b);
        wanted.set(
            Number(key("arrowleft", "a")) - Number(key("arrowright", "d")),
            Number(key("arrowup", "w")) - Number(key("arrowdown", "s")),
        );
        if (wanted.lengthSq()) {
            if (wanted.lengthSq() > 1) wanted.normalize();
            flight = null;
            follow(false);
        }
        if (restoring && view.follow) {
            const blend = 1 - Math.exp(-6.5 * dt);
            const turn = T.MathUtils.euclideanModulo(restoring.yaw - view.yaw + 180, 360) - 180;
            view.yaw += turn * blend;
            view.distance = T.MathUtils.lerp(view.distance, restoring.distance, blend);
            view.pitch = T.MathUtils.lerp(view.pitch, restoring.pitch, blend);
            if (
                Math.max(
                    Math.abs(turn),
                    Math.abs(view.pitch - restoring.pitch),
                    Math.abs(view.distance - restoring.distance),
                ) < 0.04
            ) {
                Object.assign(view, restoring);
                restoring = null;
            }
        }
        if (flight) {
            const f = flight;
            f.elapsed += dt;
            const t = Math.min(1, f.elapsed / f.duration),
                u = t * t * (3 - 2 * t),
                arc = Math.sin(Math.PI * t);
            aim.lerpVectors(f.origin, f.end, u);
            aim.y += arc * arc * f.rise;
            view.yaw = T.MathUtils.euclideanModulo(f.yaw + u * f.turn + 180, 360) - 180;
            view.pitch = T.MathUtils.lerp(f.pitch0, f.pitch, u) + (Math.min(9, f.duration * 5) + f.rise * 0.12) * arc;
            view.distance = T.MathUtils.lerp(f.distance0, f.distance, u) + Math.min(18, f.duration * 10) * arc;
            if (t === 1) flight = null;
            return;
        }
        velocity.lerp(wanted, 1 - Math.exp(-dt * (wanted.lengthSq() ? 11 : 18)));
        if (velocity.lengthSq() < 0.0001) {
            velocity.set(0, 0);
            return;
        }
        if (view.map) {
            map.pan(velocity.x * dt * 455, velocity.y * dt * 455);
            return;
        }
        const v = headingDelta(velocity.x, velocity.y, dt * view.distance * 0.89);
        offset(v.x, v.y);
    }
    return { pan, look, step, cancel, resume };
}
