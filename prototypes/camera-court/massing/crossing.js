import { rocketCrossings } from "./terraces.js";
import { apronCrossings } from "./orbit-plan.js";

// 'across' is the distance between kerbs. 'along' follows the traffic on that road.
export function crossingKeeper() {
    const gate = (northSouth, near, far, at, half) => ({
        northSouth,
        near,
        far,
        at,
        half,
        request: false,
        occupied: false,
        traffic: false,
    });
    const gates = [
        ...rocketCrossings.map(([x, , w]) => gate(false, 6, 18, x + w / 2, w / 2)),
        ...apronCrossings.map(([, z, , d]) => gate(true, 16, 28, z + d / 2, d / 2)),
    ];
    function mayEnter(x, z, nextX, nextZ, level) {
        if (level !== 0) return true;
        for (const g of gates) {
            const a = g.northSouth ? x : z,
                b = g.northSouth ? nextX : nextZ;
            const kerb = a <= g.near && b > g.near ? g.near : a >= g.far && b < g.far ? g.far : null;
            if (kerb === null) continue;
            const u = g.northSouth ? z : x,
                v = g.northSouth ? nextZ : nextX;
            if (Math.abs(u + ((v - u) * (kerb - a)) / (b - a) - g.at) > g.half + 0.5) continue;
            g.request = true;
            return !g.traffic;
        }
        return true;
    }
    function pedestrians(agents, locals) {
        for (const g of gates) {
            const inside = (a) => {
                const across = g.northSouth ? a.x : a.z,
                    along = g.northSouth ? a.z : a.x;
                return a.level === 0 && across > g.near && across < g.far && Math.abs(along - g.at) < g.half + 0.45;
            };
            g.occupied = g.request || agents.some(inside) || locals.some(inside);
            g.request = false;
        }
    }
    function clearToMove(x, nextX, z, halfLength, nextZ = z) {
        return gates.every((g) => {
            const across = g.northSouth ? x : z;
            if (!g.occupied || across < g.near || across > g.far) return true;
            const along = g.northSouth ? z : x,
                next = g.northSouth ? nextZ : nextX,
                limit = g.half + halfLength + 0.8;
            return Math.abs(along - g.at) < limit || Math.abs(next - g.at) >= limit;
        });
    }
    function vehicles(cars, tramX) {
        for (const g of gates) {
            const overlaps = (along, half) => Math.abs(along - g.at) < g.half + half + 0.5;
            g.traffic =
                (!g.northSouth && overlaps(tramX, 10.56)) ||
                cars.some((c) => {
                    const across = g.northSouth ? c.x : c.z;
                    return across > g.near && across < g.far && overlaps(g.northSouth ? c.z : c.x, 2.12);
                });
        }
    }
    return { mayEnter, pedestrians, clearToMove, vehicles };
}
