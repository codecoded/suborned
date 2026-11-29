// Metre grid shared by the camera studies. A transfer can be a lift or an inclined flight.
export function buildWalkGrid({ bounds, levels, canStand, links }) {
    const [MIN_X, MIN_Z, W, H] = bounds,
        PLANE = W * H;
    const ix = (x, z, l) => (z - MIN_Z) * W + x - MIN_X + l * PLANE;
    const decode = (i) => ({
        x: (i % W) + MIN_X,
        z: Math.floor((i % PLANE) / W) + MIN_Z,
        level: Math.floor(i / PLANE),
    });
    const floor = new Uint8Array(PLANE * levels.length);
    for (let level = 0; level < levels.length; level++)
        for (let z = MIN_Z; z < MIN_Z + H; z++)
            for (let x = MIN_X; x < MIN_X + W; x++) floor[ix(x, z, level)] = canStand(x, z, level);
    const transfers = new Map();
    function attach(a, b, cost) {
        if (!walkable(a.x, a.z, a.level) || !walkable(b.x, b.z, b.level))
            throw new Error("A vertical connection has no walkable landing: " + JSON.stringify([a, b]));
        const key = ix(a.x, a.z, a.level);
        if (!transfers.has(key)) transfers.set(key, []);
        transfers.get(key).push({ ...b, cost });
    }
    for (const { a, b } of links) {
        const cost = Math.hypot(a.x - b.x, a.z - b.z) + Math.abs(levels[a.level] - levels[b.level]) + 2;
        attach(a, b, cost);
        attach(b, a, cost);
    }
    function walkable(x, z, l = 0) {
        const a = Math.round(x),
            b = Math.round(z);
        return a >= MIN_X && b >= MIN_Z && a < MIN_X + W && b < MIN_Z + H && !!floor[ix(a, b, l)];
    }
    function nearby(x, z, level, limit = 3) {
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
    function route(from, to) {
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
                if (
                    !walkable(x, z, q.level) ||
                    (dx && dz && (!walkable(x, q.z, q.level) || !walkable(q.x, z, q.level)))
                )
                    continue;
                advance(x, z, q.level, dx && dz ? Math.SQRT2 : 1);
            }
            for (const link of transfers.get(cur) || []) advance(link.x, link.z, link.level, link.cost);
        }
        if (prev[b] < 0) return null;
        const path = [];
        for (let i = b; i !== a; i = prev[i]) path.push(decode(i));
        path.reverse();
        return path;
    }
    return { walkable, nearby, route };
}
