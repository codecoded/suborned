// Select the same agents as the game's map fire order. A mixed selection
// commits the ones already drawn. An entirely holstered selection draws together.
export function shooters(agents, mask) {
    const selected = agents.filter((a, i) => (mask & (1 << i)) && a.hp > 0);
    const drawn = selected.filter(a => a.armed);
    return drawn.length ? drawn : selected;
}

export function shotChance(rules, shooter, distance) {
    const weapon = shooter.weapon;
    let chance = rules["aim-" + shooter.kind];
    if (distance <= rules["point-blank-m"]) chance += rules["sheet-range-point"];
    else if (distance > rules[weapon + "-eff-m"]) chance += rules["sheet-range-long"];
    if (shooter.moving) chance += rules["sheet-walk"];
    return Math.max(rules["sheet-min"], Math.min(rules["sheet-max"], chance));
}

export function rollShot(rules, shooter, target, distance) {
    shooter.seed = (Math.imul(1664525, shooter.seed) + 1013904223) >>> 0;
    const chance = shotChance(rules, shooter, distance);
    if (shooter.lastTarget !== target) shooter.misses = 0;
    const hit = shooter.seed / 4294967296 * 100 < chance ||
        (shooter.kind !== "rival" && shooter.misses >= rules["sheet-streak-misses"] && chance >= rules["sheet-streak-floor"]);
    shooter.misses = hit ? 0 : shooter.misses + 1;
    shooter.lastTarget = target;
    return hit;
}
