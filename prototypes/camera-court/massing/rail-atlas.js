import { lines, connections, interchange, lineOf } from "./city-rail.js";
import { office } from "./plan.js";
import { quarters } from "./three-districts.js";
const ink = "#28433f",
    paper = "#f1ebd9";
export function railAtlas(canvas, cell) {
    const ctx = canvas.getContext("2d");
    let stops = [];
    function draw(w, h, dpr) {
        const mobile = w < 650,
            top = mobile ? 99 : 112,
            bottom = h - (mobile ? 149 : 126);
        const pad = mobile ? 24 : Math.min(w * 0.14, 145),
            scale = Math.max(0.15, Math.min((w - 2 * pad) / 495, (bottom - top) / 405));
        const uv = (x, z) => [(x + 106) * scale + w / 2, (z + 14) * scale + (top + bottom) / 2];
        ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
        ctx.fillStyle = paper;
        ctx.fillRect(0, 0, w, h);
        ctx.lineCap = "round";
        ctx.lineJoin = "round";
        function path(points, color, width) {
            ctx.strokeStyle = color;
            ctx.lineWidth = width;
            ctx.beginPath();
            points.forEach(([x, z], i) => (i ? ctx.lineTo(...uv(x, z)) : ctx.moveTo(...uv(x, z))));
            ctx.stroke();
        }
        for (const r of office.roads) path(r.path, "#dedccc", Math.max(1, scale * r.width * 0.46));
        for (const l of lines) {
            path(l.outline, paper, mobile ? 6 : 9);
            path(l.outline, l.color, mobile ? 2.8 : 4.8);
        }
        const groups = new Map();
        for (const l of lines)
            for (const s of l.stops) {
                if (!groups.has(s.name)) groups.set(s.name, []);
                groups.get(s.name).push(s);
            }
        for (const [a, b] of connections) {
            const link = [
                [a.x, a.z],
                [b.x, b.z],
            ];
            path(link, ink, 8);
            path(link, paper, 4.5);
        }
        function dot(u, v, r, color, edge) {
            ctx.fillStyle = color;
            ctx.strokeStyle = edge;
            ctx.lineWidth = 1.8;
            ctx.beginPath();
            ctx.arc(u, v, r, 0, Math.PI * 2);
            ctx.fill();
            ctx.stroke();
        }
        stops = [];
        for (const [name, group] of groups) {
            for (const s of group) {
                const [u, v] = uv(s.x, s.z);
                dot(u, v, mobile ? 3.8 : 5.2, paper, group.length === 2 ? ink : lineOf(s).color);
            }
            const s = group[0],
                [x, z] = uv(
                    s.x,
                    name === "Rocket Market" ? Math.max(...group.map((p) => p.z)) : Math.min(...group.map((p) => p.z)),
                ),
                south = name === "Western Park" || name === "Sunset Promenade";
            const dx = name === "Rocket Market" ? -9 : 0,
                dy = south ? 17 : name === "Rocket Market" ? 19 : name === "Clock Hall" ? -13 : -15;
            const lx = x + dx,
                ly = z + dy;
            ctx.font = (group.length === 2 ? "bold " : "600 ") + (mobile ? 11 : 14) + "px system-ui";
            ctx.textAlign = "center";
            ctx.textBaseline = "middle";
            ctx.lineWidth = 4;
            ctx.strokeStyle = paper;
            ctx.strokeText(name, lx, ly);
            ctx.fillStyle = ink;
            ctx.fillText(name, lx, ly);
            const half = ctx.measureText(name).width / 2,
                quarter = quarters.find((d) => d.area === s.area);
            if (quarter) {
                const textY = ly + (south ? 1 : -1) * (mobile ? 12 : 15);
                ctx.font = (mobile ? "10" : "12") + "px Georgia,serif";
                ctx.strokeText(quarter.landmark, lx, textY);
                ctx.fillText(quarter.landmark, lx, textY);
            }
            stops.push({ s, x, z, lx, ly, half, quarter });
        }
        for (const t of cell.trains) {
            const [x, y] = uv(t.x, t.z);
            ctx.save();
            ctx.translate(x, y);
            ctx.rotate(Math.atan2(t.dz, t.dx));
            ctx.fillStyle = lineOf(t.line.stops[0]).color;
            ctx.strokeStyle = paper;
            ctx.lineWidth = 1.1;
            ctx.beginPath();
            ctx.roundRect(-5, -2.5, 10, 5, 2);
            ctx.fill();
            ctx.stroke();
            ctx.restore();
        }
        const a = cell.agents[Math.max(0, cell.selected)],
            [x, y] = uv(a.x, a.z);
        ctx.fillStyle = "#f6c675";
        ctx.strokeStyle = ink;
        ctx.lineWidth = 1.6;
        ctx.beginPath();
        ctx.moveTo(x, y - 7);
        ctx.lineTo(x + 5, y);
        ctx.lineTo(x, y + 7);
        ctx.lineTo(x - 5, y);
        ctx.closePath();
        ctx.fill();
        ctx.stroke();
        const v = mobile ? 76 : 48;
        let u = mobile ? 15 : 255;
        ctx.textBaseline = "middle";
        ctx.textAlign = "left";
        for (const l of lines) {
            ctx.fillStyle = l.color;
            ctx.fillRect(u, v - 2, mobile ? 13 : 23, 4);
            u += mobile ? 18 : 30;
            ctx.font = (mobile ? "600 11" : "600 13") + "px system-ui";
            ctx.fillStyle = ink;
            ctx.fillText(l.name, u, v);
            u += ctx.measureText(l.name).width + (mobile ? 12 : 21);
        }
    }
    function stationAt(x, y) {
        const m = stops.find(
            (s) => Math.hypot(x - s.x, y - s.z) < 14 || (Math.abs(x - s.lx) < s.half + 3 && Math.abs(y - s.ly) < 11),
        );
        if (!m) return null;
        const link = interchange(m.s);
        return (
            m.s.name +
            " · " +
            lineOf(m.s).name +
            (link ? " and " + lineOf(link).name + " interchange" : " Line") +
            (m.quarter ? " · " + m.quarter.landmark : "")
        );
    }
    return { draw, stationAt };
}
