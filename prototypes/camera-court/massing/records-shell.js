import { paint as p } from "./kit.js";
import records from "../../airmail/game/records/records_interior.json" with { type: "json" };

// Group faces by side so the squad camera can open only the wall it looks through.
export function recordsShell(k, x, z, w, d, h) {
    const rear = z - d / 2, front = z + d / 2 - 3.52;
    const west = x - w / 2, east = x + w / 2;
    const thickness = 0.19;
    const panel = (cx, cy, cz, sx, sy, sz) => k.block(cx, cy, cz, sx, sy, sz, p.stone);
    k.section("records_rear");
    panel(x, h / 2, rear + thickness / 2, w, h, thickness);
    k.section("records_east");
    panel(east - thickness / 2, h / 2, (front + rear) / 2, thickness, h, front - rear);
    k.section("records_west");
    const strip = (a, b, base, top) => panel(west + thickness / 2, (base + top) / 2, (a + b) / 2, thickness, top - base, b - a);
    const sill = records.skywalkFloor - records.streetFloor;
    const doorA = records.staffDoorZ - records.staffDoorWidth / 2, doorB = doorA + records.staffDoorWidth;
    const [winA, winB, bottom, head] = records.westWindow;
    strip(rear, doorA, 0, h);
    strip(doorA, doorB, 0, sill);
    strip(doorA, doorB, sill + records.staffDoorHeight, h);
    strip(doorB, winA, 0, h);
    strip(winA, winB, 0, bottom - records.streetFloor);
    strip(winA, winB, head - records.streetFloor, h);
    strip(winB, front, 0, h);
    k.section("records");
    for (const sign of [-1, 1]) {
        const jamb = 3.76;
        panel(x + sign * (w / 2 + jamb) / 2, h / 2, front - thickness / 2, w / 2 - jamb, h, thickness);
    }
    k.section("records_roof");
    panel(x, h - thickness / 2, (rear + front) / 2, w, thickness, front - rear);
    panel(x, (h + 12.0) / 2, front - thickness / 2, 7.52, h - 12.0, thickness);
    k.section("records");
}
