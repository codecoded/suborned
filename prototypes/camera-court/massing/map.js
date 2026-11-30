import { gardenBeds, naveSills, nave, gardenSites } from "./orbit-plan.js";
import { cabinPoint } from "./landings.js";
import { localTowers } from "./tower-sites.js";
import { office, plots, surfaces, masses, crossings, lifts, stairs, columns, shaft, publicPassages } from "./plan.js";
import { terraces, marketNeighbours } from "./terraces.js";
import { tables, patioBeds } from "./cafe-plan.js";
import { forecourtBeds } from "./skytrain-route.js";
import { platforms, lines } from "./city-rail.js";
import { railAtlas } from "./rail-atlas.js";
import { ferryOutline } from "./atomic-ferry.js";
import { quarters, tidal, zephyr, zephyrPortals, pools } from "./three-districts.js";
import { surveyBounds } from "./survey-camera.js";
const ink = "#264344",
    levels = ["#b3c1b6", "#68a496", "#cd906d", "#729f9a"];
const annotations = [
    ["FOUNTAIN COURT", -59, -16],
    ["CAFÉ", -76.5, -12],
    ["CIVIC RECORDS", 0, -13],
    ["CLOCK HALL", -42, -32],
    ["DISPATCH", -15, -31],
    ["ROCKET LANE", -54, 12],
    ["ROCKET MARKET", -74, 29],
    ["TRAMWORKS", -48, 29.5],
    ...gardenSites.slice(0, 3).map((s, i) => [s.name.toUpperCase(), s.at.x, [-35, 2, -21][i]]),
];
export function planView(canvas, cell, showCircuit = false, gardens = false) {
    const g = canvas.getContext("2d"),
        atlas = railAtlas(canvas, cell);
    let w = 1,
        h = 1,
        dpr = 1;
    const s = gardens
        ? { x: 48, z: -19, span: 102 }
        : showCircuit
          ? { x: -23.5, z: -8, span: 204 }
          : { x: -37, z: -7, span: 152 };
    function resize(width, height) {
        w = width;
        h = height;
        dpr = Math.min(window.devicePixelRatio || 1, 2);
        canvas.width = Math.round(w * dpr);
        canvas.height = Math.round(h * dpr);
    }
    const scale = () => Math.min(w / s.span, h / (s.span * 0.57));
    const at = (x, z) => [(x - s.x) * scale() + w / 2, (z - s.z) * scale() + h / 2];
    const world = (u, v) => ({ x: (u - w / 2) / scale() + s.x, z: (v - h / 2) / scale() + s.z });
    function bound() {
        s.x = Math.max(surveyBounds[0], Math.min(surveyBounds[2], s.x));
        s.z = Math.max(surveyBounds[1], Math.min(surveyBounds[3], s.z));
    }
    function pan(dx, dy) {
        s.x -= dx / scale();
        s.z -= dy / scale();
        bound();
    }
    function zoom(f, u = w / 2, v = h / 2) {
        const before = world(u, v);
        s.span = Math.max(35, Math.min(900, s.span * f));
        const after = world(u, v);
        s.x += before.x - after.x;
        s.z += before.z - after.z;
        bound();
    }
    function draw(level, rail = false) {
        if (rail) {
            atlas.draw(w, h, dpr);
            return;
        }
        const k = scale();
        g.setTransform(dpr, 0, 0, dpr, 0, 0);
        g.fillStyle = "#e6e5d9";
        g.fillRect(0, 0, w, h);
        g.save();
        g.translate(w / 2 - s.x * k, h / 2 - s.z * k);
        g.scale(k, k);
        function rect(r, fill, stroke) {
            if (fill) {
                g.fillStyle = fill;
                g.fillRect(...r);
            }
            if (stroke) {
                g.strokeStyle = stroke;
                g.lineWidth = 0.15;
                g.strokeRect(...r);
            }
        }
        function path(points, color, width, dash = []) {
            g.strokeStyle = color;
            g.lineWidth = width;
            g.lineJoin = "round";
            g.setLineDash(dash);
            g.beginPath();
            points.forEach(([x, z], i) => (i ? g.lineTo(x, z) : g.moveTo(x, z)));
            g.stroke();
            g.setLineDash([]);
        }
        function circle(x, z, r, fill, stroke, width = 0.2) {
            g.beginPath();
            g.arc(x, z, r, 0, 2 * Math.PI);
            if (fill) {
                g.fillStyle = fill;
                g.fill();
            }
            if (stroke) {
                g.lineWidth = width;
                g.strokeStyle = stroke;
                g.stroke();
            }
        }
        for (const b of office.neighbourhood) rect([b.b[0], b.b[1], b.a[0] - b.b[0], b.a[1] - b.b[1]], "#d7d8cd");
        for (const { x, z, w, d, base } of localTowers) {
            if (!base) rect([x - w / 2, z - d / 2, w, d], "#aab7af", "#86968d");
        }
        for (const [, x, z, w, d] of marketNeighbours) rect([x - w / 2, z - d / 2, w, d], "#b9c3b8", "#929e94");
        for (const r of office.roads) path(r.path, "#b9c0ba", r.width);
        for (const r of plots) rect(r, "#f4f0e2", "#83918a");
        function polygon(points, fill, stroke) {
            g.beginPath();
            points.forEach(([x, z], i) => (i ? g.lineTo(x, z) : g.moveTo(x, z)));
            g.closePath();
            g.fillStyle = fill;
            g.fill();
            g.strokeStyle = stroke;
            g.lineWidth = 0.17;
            g.stroke();
        }
        for (const q of quarters) {
            polygon(q.walk, "#f3eddb", "#819185");
            const [ox, oz] = q.origin;
            if (q === tidal) {
                for (const pool of pools)
                    polygon(
                        pool.map(([x, z]) => [x + ox, z + oz]),
                        "#8cbfb9",
                        "#638e89",
                    );
                circle(ox + 18, oz - 9, 4.86, "#c1d0c0", "#84988d");
            }
            if (q === zephyr) {
                polygon(
                    ferryOutline.map(([x, z]) => [ox + x, oz + z]),
                    "#e0c8a6",
                    "#7c8f88",
                );
                for (const z of zephyrPortals)
                    path(
                        [
                            [ox - 13, oz + z],
                            [ox + 13, oz + z],
                        ],
                        "#8fa49b",
                        0.65,
                    );
            }
        }
        crossings.forEach((r) => rect(r, "#dce1cd"));
        for (const t of terraces) {
            rect(t.rect, "#e3d4b9", "#ac997c");
            for (const step of t.treads) rect(step.rect, "#eddfca", "#ac997c");
        }
        for (const m of masses) {
            if (!m.polygon) {
                rect(m.rect, "#889993", "#647977");
                continue;
            }
            g.beginPath();
            m.polygon.forEach(([x, z], i) => (i ? g.lineTo(x, z) : g.moveTo(x, z)));
            g.closePath();
            g.fillStyle = "#889993";
            g.fill();
            g.strokeStyle = "#647977";
            g.lineWidth = 0.15;
            g.stroke();
        }
        for (const porch of Object.values(publicPassages)) rect(porch, "#f4f0e2");
        for (const t of tables) {
            for (const c of t.chairs) circle(c.x, c.z, 0.27, "#927d68");
            circle(t.x, t.z, t.parasol ? 0.78 : 0.52, t.parasol ? "#a97962" : "#dac5a0", "#887962", 0.11);
        }
        const { x: nx, z: nz, length: hallLength, radius } = nave;
        rect([nx - hallLength / 2, nz - radius, hallLength, 2 * radius], null, "#69a298");
        for (const [x, z, w, d] of naveSills) rect([x - w / 2, z - d / 2, w, d], "#648e88");
        for (const beds of [patioBeds, forecourtBeds, gardenBeds])
            for (const [x, z, w, d] of beds) rect([x - w / 2, z - d / 2, w, d], "#8da285");
        circle(...office.fountain, 3.6, "#a4bcb4", "#66857e");
        circle(...office.fountain, 0.73, "#637c77");
        for (const l of [1, 2, 3]) {
            g.globalAlpha = l === level ? 0.81 : 0.19;
            g.fillStyle = levels[l];
            g.beginPath();
            for (const r of surfaces[l]) g.rect(...r);
            g.fill();
            g.globalAlpha = 1;
        }
        g.globalAlpha = level === 2 ? 1 : 0.52;
        for (const line of lines) {
            path(line.outline, "#f5eee1", 1.65);
            path(line.outline, line.color, 0.62);
        }
        for (const s of platforms) {
            const r = s.platform;
            rect(r, level === 2 ? "#d3af87" : null, "#9f785e");
            path(
                [
                    [r[0], s.edge],
                    [r[0] + r[2], s.edge],
                ],
                "#a46949",
                0.34,
            );
        }
        g.globalAlpha = 1;
        for (const t of cell.trains) {
            path(
                [
                    [t.x - t.dx * 3.6, t.z - t.dz * 3.6],
                    [t.x + t.dx * 3.6, t.z + t.dz * 3.6],
                ],
                "#934834",
                1.62,
            );
            circle(t.x + t.dx * 3.6, t.z + t.dz * 3.6, 0.68, "#faf1d0", "#834c3f", 0.18);
        }
        for (const p of columns) circle(p.x, p.z, 0.3, "#59716b");
        for (const f of stairs) {
            const points = [
                [f.a.x, f.a.z],
                [f.b.x, f.b.z],
            ];
            path(points, "#ece9db", f.width);
            path(points, "#7c8980", f.width, [0.16, 0.63]);
        }
        for (const l of lifts) {
            const o = shaft(l);
            circle(o.x, o.z, o.r, "#f2f2da", "#496f67", 0.28);
            circle(o.x, o.z, 0.78, null, "#769e92", 0.18);
            if (l.stops.includes(level)) {
                const end = cabinPoint(l, 0, 1.18);
                path(
                    [
                        [l.x, l.z],
                        [end.x, end.z],
                    ],
                    "#f2f2da",
                    1.5,
                );
                path(
                    [
                        [l.x, l.z],
                        [end.x, end.z],
                    ],
                    "#617d76",
                    0.18,
                );
            }
        }
        const a = cell.agents[cell.selected < 0 ? 0 : cell.selected];
        if (a.path.length) path([[a.x, a.z], ...a.path.map((q) => [q.x, q.z])], "#9c651f", 0.28, [0.6, 0.45]);
        cell.agents.forEach((a, i) => {
            const focus = cell.selected < 0 || cell.selected === i;
            circle(a.x, a.z, Math.max(0.45, 4.5 / k), focus ? "#ffc663" : "#b3cdc0", "#2f514a", 0.23);
        });
        g.restore();
        g.textAlign = "center";
        g.textBaseline = "middle";
        const districtNames = quarters.flatMap((q) => {
            const names = [[q.landmark.toUpperCase(), q.origin[0], q.origin[1] + (q === zephyr ? 26 : -34)]];
            if (k > 4)
                for (const site of q.places.filter((p) => p.at.level === level)) {
                    names.push([site.name, site.at.x, site.at.z]);
                }
            return names;
        });
        for (const [name, x, z] of [...annotations, ...districtNames]) {
            const v = at(x, z);
            g.font = "600 " + Math.min(13, Math.max(9, k * 0.93)) + "px system-ui";
            g.lineWidth = 3;
            g.strokeStyle = "#edede0";
            g.strokeText(name, ...v);
            g.fillStyle = ink;
            g.fillText(name, ...v);
        }
        if (level >= 2)
            for (const s of platforms.filter((s) => s.at.level === level)) {
                const v = at(s.x, s.at.z);
                g.font = "600 " + Math.min(13, Math.max(9, k * 0.93)) + "px system-ui";
                g.lineWidth = 3;
                g.strokeStyle = "#f4ece1";
                g.strokeText(s.name + " station", ...v);
                g.fillStyle = ink;
                g.fillText(s.name + " station", ...v);
            }
        const length = 10 * k,
            x = w - 42 - length,
            y = h - (w < 700 ? 145 : 100);
        g.strokeStyle = ink;
        g.lineWidth = 1.5;
        g.beginPath();
        g.moveTo(x, y - 4);
        g.lineTo(x, y);
        g.lineTo(x + length, y);
        g.lineTo(x + length, y - 4);
        g.stroke();
        g.font = "11px system-ui";
        g.textAlign = "center";
        g.fillStyle = ink;
        g.fillText("10 m", x + length / 2, y - 10);
        g.fillText("↑  N", x + length / 2, y - 28);
    }
    return { state: s, stationAt: atlas.stationAt, resize, world, pan, zoom, draw };
}
