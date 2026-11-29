import * as T from "three";

// One continuous mesh for a shaped sheet. Reverse the face order for a lining or soffit.
export function sheet(columns, rows, point, reverse = false) {
    const vertices = [],
        triangles = [];
    for (let j = 0; j <= rows; j++)
        for (let i = 0; i <= columns; i++) {
            vertices.push(...point(i / columns, j / rows));
            if (i === columns || j === rows) continue;
            const a = j * (columns + 1) + i,
                b = a + 1,
                c = b + columns + 1,
                d = c - 1;
            triangles.push(...(reverse ? [a, c, b, a, d, c] : [a, b, c, a, c, d]));
        }
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(vertices, 3));
    g.setIndex(triangles);
    g.computeVertexNormals();
    return g;
}

// Painted sans-serif cinema and post letters, in a single batch with their building.
// Coordinates are tenths of the letter height, read upwards from the baseline.
const letters = {
    A: ["00 3a 4a 70", "15 55"],
    C: ["79 5a 2a 09 01 20 50 71"],
    E: ["7a 0a 00 70", "05 55"],
    H: ["00 0a", "70 7a", "05 75"],
    I: ["0a 6a", "3a 30", "00 60"],
    L: ["0a 00 70"],
    M: ["00 0a 35 4a 7a 70"],
    O: ["20 50 72 78 5a 2a 08 02 20"],
    P: ["00 0a 5a 79 76 55 05"],
    R: ["00 0a 5a 79 76 55 05", "35 70"],
    S: ["79 5a 2a 08 06 25 55 74 72 50 20 01"],
    T: ["0a 7a", "4a 40"],
    U: ["0a 02 20 50 72 7a"],
    Y: ["0a 45 7a", "45 40"],
};
export function lettering(k, word, x, y, z, size, colour, yaw = 0, upright = false) {
    const faces = [];
    const width = (word.length - 1) * 0.98 + 0.7;
    for (const [i, char] of [...word].entries()) {
        for (const path of letters[char] || []) {
            const pts = path
                .split(" ")
                .map((t) => [
                    parseInt(t[0], 16) / 10 + (upright ? -0.35 : i * 0.98 - width / 2),
                    parseInt(t[1], 16) / 10 - (upright ? i * 1.34 : 0),
                ]);
            for (let j = 1; j < pts.length; j++) {
                const [a, b] = pts[j - 1],
                    [c, d] = pts[j],
                    len = Math.hypot(c - a, d - b);
                const ox = ((d - b) / len) * 0.055,
                    oy = ((a - c) / len) * 0.055;
                const corners = [
                    [a + ox, b + oy],
                    [c + ox, d + oy],
                    [c - ox, d - oy],
                    [a - ox, b - oy],
                ];
                for (const idx of [0, 1, 2, 0, 2, 3]) faces.push(corners[idx][0] * size, corners[idx][1] * size, 0);
            }
        }
    }
    const g = new T.BufferGeometry();
    g.setAttribute("position", new T.Float32BufferAttribute(faces, 3));
    g.computeVertexNormals();
    k.put(g, x, y, z, colour, { yaw });
}
