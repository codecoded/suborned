// Place the viaduct feet on verges; the upper cradle can overhang a road.
import { lines } from "./city-rail.js";
import { expressVerge } from "./pier-survey.js";
export const expressPiers = lines.slice(1).flatMap((line) => {
    const count = Math.ceil(line.length / 32);
    return Array.from({ length: count }, (_, i) => {
        const distance = ((i + 0.5) * line.length) / count;
        const p = line.pose(line.id === "sunset" && i === 0 ? 5.5 : distance);
        // Carry the terminal over Rocket Lane from the Market kerb; the north
        // pavement frames the Exchange crown from the fountain.
        const marketEnd = line.id === "sunset" && i === 0;
        const [x, z] = expressVerge(p.x, marketEnd ? 19.15 : p.z);
        return { line, x, z, headX: p.x, headZ: p.z, dx: p.dx, dz: p.dz };
    });
});
