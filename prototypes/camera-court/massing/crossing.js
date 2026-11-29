import { rocketCrossings, southPlot } from "./terraces.js";

// A party at the kerb requests the crossing. A car or either half of the
// tram already on it clears first. Vehicles approaching an occupied crossing wait.
export function crossingKeeper() {
    const north = 6,
        south = southPlot[1];
    const gates = rocketCrossings.map(([x, , w]) => ({
        x: x + w / 2,
        half: w / 2,
        request: false,
        occupied: false,
        traffic: false,
    }));
    function mayEnter(x, z, nextX, nextZ, level) {
        if (level !== 0) return true;
        const kerb = z <= north && nextZ > north ? north : z >= south && nextZ < south ? south : null;
        if (kerb === null) return true;
        const at = x + ((nextX - x) * (kerb - z)) / (nextZ - z);
        const gate = gates.find((g) => Math.abs(at - g.x) <= g.half + 0.5);
        if (!gate) return true;
        gate.request = true;
        return !gate.traffic;
    }
    function pedestrians(agents, locals) {
        for (const g of gates) {
            const inside = (a) => a.level === 0 && a.z > north && a.z < south && Math.abs(a.x - g.x) < g.half + 0.45;
            g.occupied = g.request || agents.some(inside) || locals.some(inside);
            g.request = false;
        }
    }
    function clearToMove(x, nextX, z, halfLength) {
        if (z < north || z > south) return true;
        return gates.every((g) => {
            if (!g.occupied) return true;
            const limit = g.half + halfLength + 0.8;
            return Math.abs(x - g.x) < limit || Math.abs(nextX - g.x) >= limit;
        });
    }
    function vehicles(cars, tramX) {
        for (const g of gates) {
            const overlaps = (x, half) => Math.abs(x - g.x) < g.half + half + 0.5;
            g.traffic = overlaps(tramX, 10.56) || cars.some((c) => c.z > north && c.z < south && overlaps(c.x, 2.12));
        }
    }
    return { mayEnter, pedestrians, clearToMove, vehicles };
}
