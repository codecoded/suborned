// Place the viaduct feet on verges; the upper cradle can overhang a road.
import office from "../../airmail/game/records/office_precinct.json";
import { lines } from "./city-rail.js";
function footAt(p) {
    let best = Infinity,
        foot = [p.x, p.z];
    for (const road of office.roads)
        for (let i = 1; i < road.path.length; i++) {
            const [x, z] = road.path[i - 1],
                [bx, bz] = road.path[i],
                dx = bx - x,
                dz = bz - z,
                len = Math.hypot(dx, dz);
            if (!len) continue;
            const t = Math.max(0, Math.min(1, ((p.x - x) * dx + (p.z - z) * dz) / (len * len)));
            const cx = x + t * dx,
                cz = z + t * dz,
                d = Math.hypot(p.x - cx, p.z - cz);
            if (d >= best || d > road.width / 2 + 1) continue;
            const sign = (p.x - cx) * dz - (p.z - cz) * dx < 0 ? -1 : 1;
            foot = [cx + (sign * (road.width / 2 + 1.15) * dz) / len, cz - (sign * (road.width / 2 + 1.15) * dx) / len];
            best = d;
        }
    return foot;
}
export const expressPiers = lines.slice(1).flatMap((line) => {
    const count = Math.ceil(line.length / 32);
    return Array.from({ length: count }, (_, i) => {
        const distance = ((i + 0.5) * line.length) / count;
        const p = line.pose(line.id === "sunset" && i === 0 ? 5.5 : distance);
        // Carry the terminal over Rocket Lane from the Market kerb; the north
        // pavement frames the Exchange crown from the fountain.
        const [x, z] = line.id === "sunset" && i === 0 ? [p.x, 19.15] : footAt(p);
        return { line, x, z, headX: p.x, headZ: p.z, dx: p.dx, dz: p.dz };
    });
});
