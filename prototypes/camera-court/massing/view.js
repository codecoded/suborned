import { start } from "./plan.js";

export const walkLens = { fov: 59, near: 0.16, far: 1350 };
export const openingView = { pitch: 22.05, yaw: 19, distance: 16.5 };
const radians = Math.PI / 180;

export function startingFocus(out) {
    out.set(0, 1.12, 0);
    for (const a of start) {
        out.x += a.x / start.length;
        out.z += a.z / start.length;
    }
    return out;
}

export function positionWalkCamera(camera, focus, view, skylineBias = 18) {
    const pitch = view.pitch * radians,
        yaw = view.yaw * radians,
        r = view.distance * Math.cos(pitch);
    const x = focus.x + Math.sin(yaw) * r,
        y = focus.y + Math.sin(pitch) * view.distance,
        z = focus.z + Math.cos(yaw) * r;
    camera.position.set(x, y, z);
    const look = pitch - (Math.min(skylineBias, view.pitch * 0.82) + (view.skyTilt ?? 0)) * radians;
    camera.lookAt(x - Math.sin(yaw) * Math.cos(look), y - Math.sin(look), z - Math.cos(yaw) * Math.cos(look));
    camera.updateMatrixWorld();
}
