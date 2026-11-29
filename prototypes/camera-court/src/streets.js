// All dimensions are metres. The same footprints drive street furniture placement,
// command routing and the study's opaque-building sightline test.
export const levels = [0, 9.43, 24];
export const tramDeck = { x: 18, z: 1, w: 6, d: 40 };
export const skyDeck = { x: -4, z: -15, w: 50, d: 6 };
export const lifts = [
    { x: 18, z: -15, stops: [0, 1, 2] },
    { x: 18, z: 18, stops: [0, 1] },
    { x: -26, z: -15, stops: [0, 2] },
];
export const sites = {
    court: { label: "Post counter", x: 1, z: 12, level: 0 },
    crossing: { label: "Tram crossing", x: -7, z: 2, level: 0 },
    tram: { label: "Tram deck · 9 m", x: 18, z: 3, level: 1 },
    sky: { label: "Sky concourse · 24 m", x: 1, z: -15, level: 2 },
    passage: { label: "West passage", x: -23, z: 14, level: 0 },
};
export const solids = [];
export function footprint(x, z, w, d, h) {
    solids.push({ x, z, w, d, h });
}
export function inside(r, x, z, pad = 0) {
    return Math.abs(x - r.x) <= r.w / 2 + pad && Math.abs(z - r.z) <= r.d / 2 + pad;
}
const W = 109,
    H = 77,
    MIN_X = -54,
    MIN_Z = -39,
    PLANE = W * H;
let floor;
const ix = (x, z, l) => (z - MIN_Z) * W + x - MIN_X + l * PLANE;
const decode = (i) => ({ x: (i % W) + MIN_X, z: Math.floor((i % PLANE) / W) + MIN_Z, level: Math.floor(i / PLANE) });
export function bakeWalks() {
    floor = new Uint8Array(PLANE * 3);
    for (let z = MIN_Z; z < MIN_Z + H; z++)
        for (let x = MIN_X; x < MIN_X + W; x++) {
            floor[ix(x, z, 0)] = !solids.some((s) => inside(s, x, z, 0.32));
            floor[ix(x, z, 1)] = inside(tramDeck, x, z, -0.42);
            floor[ix(x, z, 2)] = inside(skyDeck, x, z, -0.42);
        }
    for (const lift of lifts) for (const l of lift.stops) floor[ix(lift.x, lift.z, l)] = 1;
}
export function walkable(x, z, l = 0) {
    const a = Math.round(x),
        b = Math.round(z);
    return a >= MIN_X && b >= MIN_Z && a < MIN_X + W && b < MIN_Z + H && !!floor[ix(a, b, l)];
}
export function nearby(x, z, level, limit = 3) {
    const xx = Math.round(x),
        zz = Math.round(z);
    for (let radius = 0; radius <= limit; radius++) {
        let best = null,
            dist = Infinity;
        for (let j = -radius; j <= radius; j++)
            for (let i = -radius; i <= radius; i++) {
                if (Math.max(Math.abs(i), Math.abs(j)) !== radius || !walkable(xx + i, zz + j, level)) continue;
                const d = (xx + i - x) ** 2 + (zz + j - z) ** 2;
                if (d < dist) {
                    dist = d;
                    best = { x: xx + i, z: zz + j, level };
                }
            }
        if (best) return best;
    }
    return null;
}
const dirs = [
    [1, 0],
    [-1, 0],
    [0, 1],
    [0, -1],
    [1, 1],
    [1, -1],
    [-1, 1],
    [-1, -1],
];
// A small A* grid connects the three walks only at their physical lift landings.
export function route(from, to) {
    const start = nearby(from.x, from.z, from.level),
        end = nearby(to.x, to.z, to.level);
    if (!start || !end) return null;
    const a = ix(start.x, start.z, start.level),
        b = ix(end.x, end.z, end.level);
    if (a === b) return [end];
    const prev = new Int32Array(floor.length).fill(-1),
        cost = new Float32Array(floor.length).fill(Infinity);
    const heap = [];
    function push(item) {
        let i = heap.length;
        heap.push(item);
        while (i > 0) {
            const p = (i - 1) >> 1;
            if (heap[p][0] <= item[0]) break;
            heap[i] = heap[p];
            i = p;
        }
        heap[i] = item;
    }
    function pop() {
        const first = heap[0],
            last = heap.pop();
        if (heap.length) {
            let i = 0;
            while (2 * i + 1 < heap.length) {
                let c = 2 * i + 1;
                if (c + 1 < heap.length && heap[c + 1][0] < heap[c][0]) c++;
                if (heap[c][0] >= last[0]) break;
                heap[i] = heap[c];
                i = c;
            }
            heap[i] = last;
        }
        return first;
    }
    cost[a] = 0;
    push([0, a]);
    while (heap.length) {
        const [, cur] = pop();
        if (cur === b) break;
        const q = decode(cur);
        function advance(x, z, l, step) {
            const dest = ix(x, z, l),
                g = cost[cur] + step;
            if (g + 0.0001 >= cost[dest]) return;
            prev[dest] = cur;
            cost[dest] = g;
            push([g + Math.hypot(x - end.x, z - end.z) + Math.abs(levels[l] - levels[end.level]), dest]);
        }
        for (const [dx, dz] of dirs) {
            const x = q.x + dx,
                z = q.z + dz;
            if (!walkable(x, z, q.level) || (dx && dz && (!walkable(x, q.z, q.level) || !walkable(q.x, z, q.level))))
                continue;
            advance(x, z, q.level, dx && dz ? Math.SQRT2 : 1);
        }
        for (const lift of lifts)
            if (q.x === lift.x && q.z === lift.z && lift.stops.includes(q.level))
                for (const l of lift.stops)
                    if (l !== q.level) advance(q.x, q.z, l, Math.abs(levels[l] - levels[q.level]) + 2);
    }
    if (prev[b] < 0) return null;
    const path = [];
    for (let i = b; i !== a; i = prev[i]) path.push(decode(i));
    path.reverse();
    return path;
}
