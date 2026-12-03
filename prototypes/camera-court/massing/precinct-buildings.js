// Each lot is measured in metres. Design in the street-facing frame (+Z), then
// rotate the complete building, including the glass and the return elevations.
import { paint } from "./kit.js";
import { bevel, chamfer, oval, rectangle, rounded, section, shell } from "./sections.js";
import { finish } from "./architectural-finishes.js";

const porcelain = { tower: true, surface: finish.porcelain };
const limestone = { tower: true, surface: finish.limestone };
const bronze = { tower: true, surface: finish.bronze };
const enamel = { tower: true, surface: finish.enamel };
const nickel = { tower: true, surface: finish.nickel };
const glazing = { window: true, tower: true, unbrokenPane: true };
const colours = {
    warmStone: 0xe2ccb0,
    ivory: 0xecddc6,
    orange: 0xab5035,
    blue: 0x294e78,
    brass: 0xb79566,
    copper: 0xae6749,
    blueGlass: 0x304e64,
    smoke: 0x45575d,
};
const bays = (bayUse) => ({ tower: true, floors: true, bayUse, surface: finish.limestone });

function buildingFrame(k, x, z, facing) {
    const angle = { south: 0, east: Math.PI / 2, north: Math.PI, west: -Math.PI / 2 }[facing];
    const c = Math.cos(angle),
        s = Math.sin(angle);
    function part(g, u, y, v, colour, finish) {
        k.put(g, x + u * c + v * s, y, z - u * s + v * c, colour, { ...finish, yaw: angle });
    }
    function box(u, y, v, w, h, d, colour, finish) {
        k.block(x + u * c + v * s, y, z - u * s + v * c, w, h, d, colour, 0, { ...finish, yaw: angle });
    }
    function mass(shape, rows, colour, finish, dx = 0, dz = 0) {
        part(shell(shape, rows), dx, 0, dz, colour, finish);
    }
    return { part, box, mass };
}

function clippedRoof(width, depth, height, dx = 0, dz = 0) {
    return [
        [height - 0.3, width - 0.3, depth - 0.3, dx, dz],
        [height - 0.15, width, depth, dx, dz],
        [height, width - 0.16, depth - 0.16, dx, dz],
    ];
}

// An entrance sits behind its two end jambs. There is a real soffit and return
// to catch the low sun. Larger footprints get a correspondingly wider canopy.
function entrance(f, front, width, clearHeight, colour, at = 0) {
    const overhang = Math.min(1.35, width * 0.16);
    const jamb = Math.min(0.48, width * 0.07);
    f.box(at, clearHeight * 0.5, front + 0.055, width - jamb * 2, clearHeight, 0.11, colours.smoke, glazing);
    for (const edge of [-1, 1]) {
        f.box(
            at + edge * (width - jamb) * 0.5,
            clearHeight * 0.5,
            front + overhang * 0.35,
            jamb,
            clearHeight,
            overhang * 0.7,
            colour,
            enamel,
        );
        f.box(
            at + edge * width * 0.17,
            clearHeight * 0.49,
            front + 0.15,
            0.075,
            clearHeight * 0.98,
            0.095,
            paint.metal,
            nickel,
        );
    }
    f.box(at, clearHeight + 0.14, front + overhang * 0.49, width + 0.34, 0.28, overhang + 0.12, paint.cap, porcelain);
    f.box(at, clearHeight + 0.22, front + overhang - 0.02, width + 0.3, 0.1, 0.12, colour, enamel);
}

// The glass end of each recording hall is recessed beneath a rolled metal hood.
function vaultProfile(radius, rise, skin, samples = 10) {
    const arc = (r, h, i) => [r * Math.cos((Math.PI * i) / samples), h * Math.sin((Math.PI * i) / samples)];
    const outside = Array.from({ length: samples + 1 }, (_, i) => arc(radius, rise, i));
    const inside = Array.from({ length: samples + 1 }, (_, i) => arc(radius - skin, rise - skin, samples - i));
    return { hood: outside.concat(inside), glass: inside.slice().reverse() };
}

function rolledCopper(profile, radius, rise, depth) {
    const g = section(profile, depth);
    const pos = g.attributes.position,
        normal = g.attributes.normal;
    for (let i = 0; i < pos.count; i++) {
        if (Math.abs(normal.getZ(i)) > 0.5 || (pos.getY(i) < 0.001 && Math.abs(normal.getY(i)) > 0.99)) continue;
        const nx = pos.getX(i) / (radius * radius),
            ny = pos.getY(i) / (rise * rise);
        const scale = Math.sign(nx * normal.getX(i) + ny * normal.getY(i)) / Math.hypot(nx, ny);
        normal.setXYZ(i, nx * scale, ny * scale, 0);
    }
    return g;
}
function studios(f, w, d, h) {
    const n = w >= 17 ? 3 : 2;
    const crown = Math.min((w / n) * 0.46, h * 0.21);
    const spring = h - crown - 0.28,
        pitch = (w * 0.94) / n;
    const sill = spring - Math.min(pitch * 0.87, spring * 0.48);
    f.mass(
        bevel,
        [
            [0, w * 0.94, d * 0.88],
            [sill, w * 0.94, d * 0.88],
            [sill, w * 0.92, d * 0.77],
            [spring, w * 0.92, d * 0.77],
        ],
        colours.warmStone,
        bays("civic"),
    );
    for (let i = 0; i < n; i++) {
        const x = pitch * (i - (n - 1) / 2);
        const profile = vaultProfile(pitch * 0.5, crown, 0.21);
        f.part(rolledCopper(profile.hood, pitch * 0.5, crown, d * 0.92), x, spring, 0, colours.copper, bronze);
        for (const seam of [-0.22, 0.07, 0.31])
            f.part(rolledCopper(profile.hood, pitch * 0.5, crown, 0.083), x, spring + 0.042, d * seam, colours.brass, bronze);
        for (const side of [-1, 1]) {
            // Glass stops inside the hood. A solid barrel of glazing would
            // coincide with the outer sheet and flash blue from a moving train.
            f.part(section(profile.glass, 0.065), x, spring, side * (d * 0.4 - 0.0325), colours.blueGlass, glazing);
            f.part(section(profile.hood, 0.17), x, spring + 0.035, side * d * 0.459, paint.metal, nickel);
            f.box(x, (spring + sill) / 2, side * d * 0.394, pitch - 0.37, spring - sill, 0.012 * d, colours.blueGlass, glazing);
            for (const edge of [-1, 1])
                f.box(
                    x + edge * (pitch / 2 - 0.14),
                    (spring + sill) / 2,
                    side * d * 0.411,
                    0.24,
                    spring - sill,
                    d * 0.076,
                    paint.cap,
                    porcelain,
                );
            f.box(x, sill + 0.07, side * d * 0.414, pitch - 0.1, 0.18, d * 0.077, colours.copper, bronze);
            f.box(x, sill + (spring - sill) * 0.6, side * (d * 0.4 + 0.04), pitch - 0.4, 0.09, 0.1, paint.metal, nickel);
            for (const u of [-0.22, 0.22]) {
                const height = spring - sill + crown * Math.sqrt(1 - (u / 0.5) ** 2) - 0.16;
                f.box(x + u * pitch, sill + height / 2, side * (d * 0.4 + 0.04), 0.1, height, 0.1, paint.brass, bronze);
            }
        }
    }
    entrance(f, d * 0.44, w * 0.34, Math.min(3.5, spring * 0.66), colours.copper);
}

function wireless(f, w, d, h) {
    const step = h * 0.51,
        shoulder = h * 0.72,
        roof = h * 0.81;
    f.mass(
        chamfer,
        [
            [0, w * 0.94, d * 0.86],
            [step, w * 0.94, d * 0.86],
            [step, w * 0.72, d * 0.65],
            [shoulder, w * 0.72, d * 0.65],
            [shoulder, w * 0.44, d * 0.48],
            [roof, w * 0.44, d * 0.48],
        ],
        colours.ivory,
        bays("service"),
    );
    for (const side of [-1, 1]) {
        f.box(side * w * 0.289, shoulder * 0.5, d * 0.296, 0.46, shoulder, d * 0.13, paint.metal, nickel);
        f.box(side * w * 0.204, roof * 0.5, d * 0.232, 0.35, roof, d * 0.08, paint.cap, porcelain);
    }
    const core = Math.max(1.4, w * 0.1);
    f.mass(
        oval,
        [
            [roof, core * 1.2, core * 1.2],
            [h - 0.3, core * 0.78, core * 0.78],
            [h, 0.24, 0.24],
        ],
        paint.metal,
        nickel,
    );
    for (const [level, width] of [
        [0.83, 0.48],
        [0.889, 0.4],
        [0.947, 0.31],
    ]) {
        const diameter = w * width,
            y = h * level;
        f.mass(
            oval,
            [
                [y - 0.21, diameter * 0.78, diameter * 0.78],
                [y, diameter, diameter],
                [y + 0.12, diameter * 0.98, diameter * 0.98],
                [y + 0.23, diameter * 0.66, diameter * 0.66],
            ],
            colours.blue,
            enamel,
        );
    }
    entrance(f, d * 0.43, w * 0.31, Math.min(4, step * 0.66), colours.blue);
}

function sunLoggias(f, w, d, h) {
    const levels = Math.max(2, Math.min(5, Math.round(h / 8)));
    const step = h / (levels + 0.38),
        coreWidth = w * 0.76;
    // Bedrooms stack behind the south loggias. No window wall lies across an open balcony.
    f.mass(
        bevel,
        [
            [0, coreWidth, d * 0.73],
            [h, coreWidth, d * 0.73],
        ],
        colours.ivory,
        bays("dwelling"),
        -w * 0.055,
        -d * 0.085,
    );
    f.mass(
        rounded,
        [
            [0, w * 0.23, d * 0.89],
            [h * 0.91, w * 0.23, d * 0.89],
        ],
        colours.warmStone,
        bays("dwelling"),
        w * 0.36,
        0,
    );
    f.mass(rounded, clippedRoof(w * 0.25, d * 0.91, h * 0.91 + 0.2), colours.orange, enamel, w * 0.36);
    for (let floor = 1; floor <= levels; floor++) {
        const y = step * floor,
            terraceWidth = w * (0.78 - 0.058 * floor),
            dx = -w * 0.075;
        const depth = Math.max(1.8, d * (0.195 - 0.012 * floor));
        const front = d * (0.47 - 0.018 * floor);
        f.box(dx, y - 0.16, front - depth / 2, terraceWidth, 0.32, depth, paint.cap, porcelain);
        f.box(dx, y + 0.24, front - 0.09, terraceWidth, 0.48, 0.18, colours.warmStone, limestone);
        // Stepped end screens and a broad porcelain coping make the loggias
        // read with the sun behind them as well as from the street.
        f.box(dx - terraceWidth * 0.5 + 0.18, y - step * 0.5, front - depth * 0.5, 0.36, step, depth, colours.orange, enamel);
        f.box(dx, y + 0.5, front - 0.09, terraceWidth + 0.08, 0.085, 0.21, paint.cap, porcelain);
        f.box(dx, y + 0.85, front - 0.12, terraceWidth - 0.08, 0.06, 0.06, paint.metal, nickel);
        for (const u of [-0.48, 0, 0.48])
            f.box(dx + u * terraceWidth, y + 0.676, front - 0.12, 0.06, 0.35, 0.06, paint.metal, nickel);
    }
    entrance(f, d * 0.28, w * 0.32, Math.min(3.25, step * 0.71), colours.orange, -w * 0.14);
}

function rotunda(f, w, d, h) {
    const lobby = Math.min(4.3, h * 0.28),
        drum = h * 0.69,
        shoulder = h * 0.84;
    f.mass(
        oval,
        [
            [0, w * 0.79, d * 0.79],
            [lobby, w * 0.79, d * 0.79],
        ],
        colours.warmStone,
        bays("civic"),
    );
    for (let i = 0; i < 12; i++) {
        const a = ((i + 0.5) * Math.PI) / 6;
        const x = Math.sin(a) * w * 0.45,
            z = Math.cos(a) * d * 0.45;
        f.mass(
            chamfer,
            [
                [0, 0.74, 0.74],
                [lobby - 0.6, 0.6, 0.6],
                [lobby + 0.03, 1.23, 1.23],
            ],
            paint.cap,
            porcelain,
            x,
            z,
        );
    }
    f.mass(
        oval,
        [
            [lobby, w * 0.99, d * 0.99],
            [lobby + 0.42, w, d],
            [lobby + 0.62, w * 0.96, d * 0.96],
        ],
        paint.cap,
        porcelain,
    );
    f.mass(
        oval,
        [
            [lobby + 0.62, w * 0.95, d * 0.95],
            [drum, w * 0.95, d * 0.95],
        ],
        colours.ivory,
        bays("civic"),
    );
    f.mass(
        oval,
        [
            [drum, w * 0.94, d * 0.94],
            [shoulder, w * 0.94, d * 0.94],
        ],
        colours.blueGlass,
        glazing,
    );
    for (let i = 0; i < 16; i++) {
        const a = (i * Math.PI) / 8,
            height = shoulder - drum;
        f.box(Math.sin(a) * w * 0.466, drum + height / 2, Math.cos(a) * d * 0.466, 0.16, height, 0.16, paint.brass, bronze);
    }
    const lantern = shoulder + (h - shoulder) * 0.66;
    f.mass(
        oval,
        [
            [shoulder, w, d],
            [shoulder + 0.2, w, d],
            [shoulder + 0.38, w * 0.96, d * 0.96],
            [lantern - 0.25, w * 0.62, d * 0.62],
            [lantern, w * 0.46, d * 0.46],
        ],
        colours.copper,
        bronze,
    );
    f.mass(
        oval,
        [
            [lantern, w * 0.39, d * 0.39],
            [h - 0.27, w * 0.39, d * 0.39],
        ],
        colours.blueGlass,
        glazing,
    );
    f.mass(oval, clippedRoof(w * 0.44, d * 0.44, h), colours.brass, bronze);
}

function sortingWorks(f, w, d, h) {
    const n = Math.max(2, Math.min(5, Math.round(w / 6)));
    const pitch = (w * 0.96) / n,
        rise = Math.min(h * 0.24, pitch * 0.72),
        sill = h - rise;
    f.mass(
        rectangle,
        [
            [0, w * 0.96, d * 0.91],
            [sill, w * 0.96, d * 0.91],
        ],
        colours.ivory,
        bays("service"),
    );
    for (let i = 0; i < n; i++) {
        const x = pitch * (i - (n - 1) / 2);
        const profile = [
            [-pitch * 0.5, 0],
            [pitch * 0.36, rise],
            [pitch * 0.5, rise],
            [pitch * 0.5, 0],
        ];
        // A recessed glazed north-light and a folded roof overhang share
        // the same pitch. All dimensions follow the allotted bay width.
        f.part(section(profile, d * 0.86), x, sill, 0, colours.blueGlass, glazing);
        f.part(
            section(
                [
                    [-pitch * 0.5, -0.01],
                    [pitch * 0.36, rise],
                    [pitch * 0.5, rise],
                    [pitch * 0.5, rise + 0.18],
                    [pitch * 0.34, rise + 0.18],
                    [-pitch * 0.5, 0.17],
                ],
                d * 0.94,
            ),
            x,
            sill,
            0,
            paint.metal,
            nickel,
        );
        for (const side of [-1, 1]) {
            f.box(x + pitch * 0.41, sill * 0.5, side * d * 0.456, 0.26, sill, 0.2, colours.blue, enamel);
            f.box(x + pitch * 0.14, sill + rise * 0.26, side * (d * 0.43 + 0.03), 0.11, rise * 0.52, 0.11, paint.metal, nickel);
        }
    }
    entrance(f, d * 0.455, Math.min(w * 0.52, 9), Math.min(3.8, sill * 0.7), colours.blue);
}

function ticketWings(f, w, d, h) {
    const left = w * 0.37,
        right = w * 0.32,
        dxL = (left - w) * 0.5,
        dxR = (w - right) * 0.5;
    function wing(width, dx, height) {
        const setback = height * 0.75;
        f.mass(
            rounded,
            [
                [0, width, d * 0.92],
                [setback, width, d * 0.92],
                [setback, width * 0.89, d * 0.76, 0, -d * 0.035],
                [height, width * 0.89, d * 0.76, 0, -d * 0.035],
            ],
            colours.warmStone,
            bays("civic"),
            dx,
        );
        f.mass(rounded, clippedRoof(width * 0.92, d * 0.8, height + 0.12, 0, -d * 0.035), paint.cap, porcelain, dx);
        entrance(f, d * 0.46, width * 0.62, Math.min(3.45, height * 0.37), colours.copper, dx);
    }
    wing(left, dxL, h);
    wing(right, dxR, h * 0.81);
    const bottom = h * 0.55,
        top = bottom + Math.min(h * 0.19, 4.3);
    const span = w - left - right + 0.84,
        cx = (left - right) * 0.5;
    f.box(cx, bottom + 0.14, -d * 0.075, span, 0.28, d * 0.42, colours.copper, bronze);
    f.box(cx, (bottom + top) * 0.5, -d * 0.075, span - 0.08, top - bottom - 0.27, d * 0.39, colours.blueGlass, glazing);
    for (const u of [-0.26, 0, 0.26])
        f.box(cx + span * u, (bottom + top) * 0.5, d * 0.122, 0.13, top - bottom, 0.12, paint.metal, nickel);
    f.box(cx, top, -d * 0.075, span, 0.25, d * 0.43, paint.cap, porcelain);
}

const forms = { studios, wireless, sunLoggias, rotunda, sortingWorks, ticketWings };
export function precinctBuilding(k, type, x, z, width, depth, height, facing) {
    const side = facing === "east" || facing === "west";
    forms[type](buildingFrame(k, x, z, facing), side ? depth : width, side ? width : depth, height);
}
