// All distances are metres. A flight runs from the foot (s = 0) to the top
// (s = run). The same section is used to build the treads and cut the decks.
export const stairSection = { maxRiser: 0.185, depth: 0.46, headroom: 2.2, deckDepth: 0.6, railHeight: 0.96 };
export const riserCount = (rise) => Math.ceil(rise / stairSection.maxRiser);

export function planFlight({ a, b, width, name }, levels) {
    const dx = b.x - a.x, dz = b.z - a.z;
    const run = Math.hypot(dx, dz), low = levels[a.level], rise = levels[b.level] - low;
    if (!run || (dx && dz) || !(rise > 0) || !(width > 0))
        throw new Error(`${name}: public stairs need an ascending, axis-aligned run with a positive width`);
    const ux = dx / run, uz = dz / run;
    function strip(from, to, span) {
        return [
            a.x + Math.min(ux * from, ux * to) - Math.abs(uz) * span / 2,
            a.z + Math.min(uz * from, uz * to) - Math.abs(ux) * span / 2,
            Math.abs(ux) * (to - from) + Math.abs(uz) * span,
            Math.abs(uz) * (to - from) + Math.abs(ux) * span,
        ];
    }
    const { headroom, depth, deckDepth } = stairSection;
    const distanceAt = (height) => Math.max(0, Math.min(run, (height - low) * run / rise));
    const underpass = distanceAt(low + depth + headroom);
    function landing(point, from, to) {
        return {
            rect: strip(from, to, width),
            approach: strip(from, to, width - 0.72),
            gate: { x: point.x, z: point.z, alongX: Boolean(uz), halfWidth: width / 2 + 0.14 },
        };
    }
    // An upper slab can overhang the low treads while its soffit clears a
    // pedestrian. Round the opening back to a riser, never through a tread.
    const count = riserCount(rise), going = run / count, riser = rise / count;
    function well(level) {
        if (level <= a.level || level > b.level) return null;
        const h = levels[level];
        const first = Math.floor(distanceAt(h - deckDepth - headroom - riser / 2) / going) * going;
        const last = distanceAt(h + depth + headroom);
        return strip(first, last, width + 0.28);
    }
    return {
        lower: landing(a, -2.12, 0), upper: landing(b, run, run + 2.12), well,
        // Support the low treads across their whole width. Until a person can
        // pass underneath, the sloping stair rail guards this side of the deck.
        apron: strip(0, underpass, width),
        railExclusion: strip(0, underpass, width + 0.28),
        underpass, ux, uz, run,
    };
}

// Split only slabs that actually intersect a stairwell. This also gives the
// Godot camera the same holes as the paving visible in both renderers.
export function cutDeck(rect, [x, z, w, d]) {
    const [left, near, width, depth] = rect, right = left + width, far = near + depth;
    const x0 = Math.max(left, x), x1 = Math.min(right, x + w);
    const z0 = Math.max(near, z), z1 = Math.min(far, z + d);
    if (x0 >= x1 || z0 >= z1) return [rect];
    return [
        [left, near, width, z0 - near], [left, z1, width, far - z1],
        [left, z0, x0 - left, z1 - z0], [x1, z0, right - x1, z1 - z0],
    ].filter((r) => r[2] > 0 && r[3] > 0);
}
