import { paint as p, cyl, hoop } from "./kit.js";
import { bevel, rounded, oval, rectangle, shell, section, vault } from "./sections.js";

import { archiveLantern } from "./records-flagship.js";

export const precinctKinds = new Set(["archive", "garden", "skybridge", "beacon", "lantern", "prow", "viaduct"]);

// Y is a fraction of occupied height above the podium. X and Z fractions are
// measured from the centre of the lot. Wall UVs remain in metres on every site.
export function precinctTower(k, site, opt) {
    const { x, z, w, d, h, kind, base = 0 } = site;
    const y = (f) => base + (h - base) * f;
    function mass(outline, rows, color = p.plaster, floors = true) {
        const scaled = rows.map(([f, width, depth, dx = 0, dz = 0]) => [y(f), width * w, depth * d, dx * w, dz * d]);
        k.put(shell(outline, scaled), x, 0, z, color, floors ? { ...opt, floors: true } : opt);
    }
    function plate(profile, depth, dz = 0, color = p.cap) {
        k.put(
            section(
                profile.map(([dx, f]) => [dx * w, y(f)]),
                depth * d,
            ),
            x,
            0,
            z + dz * d,
            color,
            opt,
        );
    }

    if (kind === "archive") {
        archiveLantern(k,site);
        // Occupied file stacks rise either side of the central reading rooms.
        // Each blade opens out into a buttress at its foot and a cut tip above.
        mass(bevel, [
            [0, 0.96, 0.96],
            [0.19, 0.96, 0.96],
            [0.24, 0.68, 0.74],
            [0.34, 0.51, 0.68],
        ]);
        mass(
            rectangle,
            [
                [0.24, 0.56, 0.48, 0, -0.08],
                [0.72, 0.49, 0.42, 0, -0.08],
            ],
            p.shade,
        );
        for (const s of [-1, 1]) {
            const stack = [
                [0.08, 0.32, 0.78, s * 0.31],
                [0.39, 0.245, 0.66, s * 0.28],
                [0.77, 0.245, 0.66, s * 0.28],
                [0.92, 0.218, 0.55, s * 0.27],
                [0.964, 0.115, 0.42, s * 0.235],
            ];
            mass(bevel, stack, p.stone);
            for (const dz of [-0.3, -0.1, 0.1, 0.3]) {
                const shape = [
                    [0.075, 0.11],
                    [0.49, 0.11],
                    [0.48, 0.16],
                    [0.382, 0.22],
                    [0.347, 0.28],
                    [0.337, 0.41],
                    [0.337, 0.89],
                    [0.302, 0.947],
                    [0.238, 0.983],
                    [0.167, 1],
                    [0.167, 0.38],
                    [0.157, 0.28],
                    [0.12, 0.212],
                ];
                plate(
                    shape.map(([xx, f]) => [s * xx, f]),
                    0.06,
                    dz,
                );
            }
        }
        mass(
            rectangle,
            [
                [0.655, 0.42, 0.42],
                [0.688, 0.42, 0.42],
            ],
            p.cap,
            false,
        );
        return;
    }
    if (kind === "garden") {
        // The west stair core stays on one line; apartments step back from
        // the east. Each open garden sits under the eave of the next bank.
        const banks = [
            [0, 0.22, 0.92, 0.92],
            [0.22, 0.42, 0.78, 0.85],
            [0.42, 0.61, 0.65, 0.78],
            [0.61, 0.78, 0.52, 0.7],
            [0.78, 0.916, 0.39, 0.61],
        ];
        for (const [lo, hi, width, depth] of banks) {
            const cx = (width - 0.92) * 0.48;
            mass(
                rounded,
                [
                    [lo, width, depth, cx],
                    [hi, width, depth, cx],
                ],
                p.stone,
            );
            for (const f of opt.distant ? [hi] : [(lo + hi) * 0.5, hi]) {
                mass(
                    rounded,
                    [
                        [f - 0.012, width + 0.068, depth + 0.07, cx + 0.012],
                        [f, width + 0.068, depth + 0.07, cx + 0.012],
                    ],
                    p.cap,
                    false,
                );
            }
            // Divided open loggias are visible on both long elevations.
            if (opt.distant) continue;
            for (const dz of [-1, 1]) {
                for (const off of [-0.22, 0.03, 0.27]) {
                    const dx = cx + off * width;
                    mass(
                        rectangle,
                        [
                            [lo, 0.024, 0.04, dx, dz * depth * 0.49],
                            [hi, 0.024, 0.04, dx, dz * depth * 0.49],
                        ],
                        p.plaster,
                        false,
                    );
                }
            }
        }
        for (const [dx, top] of [
            [-0.375, 0.964],
            [-0.292, 1],
            [-0.213, 0.949],
        ]) {
            mass(
                bevel,
                [
                    [0, 0.085, 0.36, dx, 0.19],
                    [top - 0.075, 0.085, 0.36, dx, 0.19],
                    [top, 0.047, 0.24, dx, 0.18],
                ],
                p.cap,
                false,
            );
        }
        return;
    }
    if (kind === "skybridge") {
        // Asymmetric inhabited uprights; the two sky lobbies really span air.
        for (const side of [-1, 1]) {
            const dx = side * 0.292;
            mass(
                rounded,
                [
                    [0, 0.39, 0.94, dx],
                    [0.115, 0.39, 0.94, dx],
                    [0.177, 0.32, 0.83, dx],
                ],
                p.stone,
            );
        }
        k.put(vault(w * 0.34, (h - base) * 0.047, w * 0.029, d * 0.59), x, y(0.09), z, p.cap, opt);
        mass(
            bevel,
            [
                [0.139, 0.47, 0.59],
                [0.158, 0.47, 0.59],
            ],
            p.stone,
        );
        for (const [dx, dz, top] of [
            [-0.309, -0.065, 1],
            [0.305, 0.055, 0.875],
        ]) {
            mass(
                bevel,
                [
                    [0.12, 0.327, 0.78, dx, dz],
                    [0.28, 0.275, 0.7, dx, dz],
                    [top - 0.18, 0.258, 0.65, dx, dz],
                    [top - 0.075, 0.205, 0.55, dx, dz],
                    [top, 0.125, 0.36, dx, dz],
                ],
                p.stone,
            );
            if (opt.distant) continue;
            for (const f of [-1, 1]) {
                mass(
                    rectangle,
                    [
                        [0.15, 0.043, 0.1, dx + f * 0.087, dz + 0.32],
                        [top - 0.075, 0.043, 0.1, dx + f * 0.074, dz + 0.27],
                        [top - 0.019, 0.035, 0.06, dx + f * 0.047, dz + 0.19],
                    ],
                    p.cap,
                    false,
                );
            }
        }
        for (const [f, depth] of [
            [0.388, 0.29],
            [0.725, 0.45],
        ]) {
            mass(
                rounded,
                [
                    [f - 0.052, 0.57, depth * 0.71],
                    [f - 0.025, 0.73, depth],
                    [f + 0.035, 0.73, depth],
                    [f + 0.043, 0.74, depth + 0.025],
                ],
                p.stone,
            );
            k.put(
                vault(w * 0.495, (h - base) * 0.034, Math.max(0.38, w * 0.017), d * depth * 0.89),
                x,
                y(f - 0.063),
                z,
                p.cap,
                opt,
            );
        }
        return;
    }
    if (kind === "beacon") {
        // Splayed legs bear an occupied observation lens. The narrow stem
        // and the openings between the legs continue down to the first hall.
        mass(
            oval,
            [
                [0, 0.93, 0.92],
                [0.075, 0.93, 0.92],
                [0.11, 0.72, 0.73],
            ],
            p.stone,
        );
        mass(
            oval,
            [
                [0.08, 0.32, 0.35],
                [0.31, 0.226, 0.24],
                [0.68, 0.155, 0.17],
                [0.731, 0.235, 0.25],
            ],
            p.shade,
        );
        for (const dz of [-0.2, 0.2]) {
            for (const s of [-1, 1]) {
                const shape = [
                    [0.45, 0.075],
                    [0.393, 0.17],
                    [0.253, 0.315],
                    [0.157, 0.51],
                    [0.126, 0.7],
                    [0.21, 0.737],
                    [0.232, 0.755],
                    [0.074, 0.747],
                    [0.066, 0.55],
                    [0.086, 0.37],
                    [0.171, 0.225],
                    [0.318, 0.075],
                ];
                plate(
                    shape.map(([xx, f]) => [s * xx, f]),
                    0.082,
                    dz,
                );
            }
        }
        mass(
            oval,
            [
                [0.711, 0.24, 0.26],
                [0.739, 0.69, 0.67],
                [0.761, 0.99, 0.95],
                [0.774, 0.99, 0.95],
                [0.777, 0.86, 0.82],
            ],
            p.cap,
            false,
        );
        mass(
            oval,
            [
                [0.776, 0.865, 0.824],
                [0.805, 0.892, 0.849],
            ],
            p.shade,
        );
        mass(
            oval,
            [
                [0.802, 0.96, 0.91],
                [0.814, 0.948, 0.9],
                [0.844, 0.49, 0.47],
                [0.851, 0.21, 0.2],
            ],
            p.plaster,
            false,
        );
        const mast = (h - base) * 0.149;
        k.put(cyl(w * 0.009, w * 0.045, mast, 12), x, y(0.851) + mast / 2, z, p.cap, opt);
        for (const [f, r] of [
            [0.875, 0.13],
            [0.915, 0.095],
        ])
            k.put(hoop(w * r, Math.max(0.18, w * 0.009), 24), x, y(f), z, p.metal, opt);
        return;
    }
    if (kind === "lantern") {
        // An octagonal shaft with a flared reading lantern and folded roof.
        const oct = Array.from({ length: 8 }, (_, i) => [
            Math.sin((i * Math.PI) / 4 + Math.PI / 8),
            Math.cos((i * Math.PI) / 4 + Math.PI / 8),
        ]);
        mass(
            oct,
            [
                [0, 0.98, 0.98],
                [0.16, 0.98, 0.98],
                [0.23, 0.67, 0.64],
                [0.55, 0.61, 0.6],
                [0.695, 0.71, 0.69],
                [0.745, 0.98, 0.92],
                [0.877, 0.91, 0.87],
            ],
            p.stone,
        );
        mass(
            oct,
            [
                [0.871, 0.99, 0.93],
                [0.888, 0.99, 0.93],
                [0.977, 0.25, 0.26],
                [1, 0.104, 0.12],
            ],
            p.cap,
            false,
        );
        if (opt.distant) return;
        for (const [ox, oz] of oct) {
            mass(
                bevel,
                [
                    [0.13, 0.056, 0.053, ox * 0.45, oz * 0.45],
                    [0.26, 0.043, 0.04, ox * 0.334, oz * 0.32],
                    [0.56, 0.044, 0.04, ox * 0.306, oz * 0.3],
                    [0.73, 0.058, 0.055, ox * 0.485, oz * 0.459],
                    [0.876, 0.04, 0.04, ox * 0.458, oz * 0.436],
                ],
                p.cap,
                false,
            );
        }
        return;
    }
    if (kind === "prow") {
        // Long habitation decks sweep into a pointed east bow; the service
        // stack is at the stern. The roof falls away along the whole block.
        const bow = [
            [-0.84, 1],
            [0.06, 1],
            [0.49, 0.8],
            [0.84, 0.43],
            [1, 0],
            [0.84, -0.43],
            [0.49, -0.8],
            [0.06, -1],
            [-0.84, -1],
            [-1, -0.73],
            [-1, 0.73],
        ];
        // A continuous sloping occupied face runs from the pointed prow up
        // to the stern. Its two projecting decks are visible along the quay.
        mass(
            bow,
            [
                [0, 0.9, 0.81, -0.035],
                [0.115, 0.9, 0.81, -0.035],
                [0.145, 1, 0.95, 0],
                [0.22, 0.985, 0.95, -0.005],
                [0.48, 0.74, 0.81, -0.13],
                [0.7, 0.51, 0.64, -0.24],
                [0.848, 0.31, 0.46, -0.317],
                [0.922, 0.17, 0.32, -0.361],
            ],
            p.stone,
        );
        for (const [f, width, depth, dx] of [
            [0.151, 1.012, 0.99, 0],
            [0.49, 0.767, 0.85, -0.121],
            [0.705, 0.53, 0.68, -0.23],
        ]) {
            mass(
                bow,
                [
                    [f - 0.011, width, depth, dx],
                    [f, width + 0.017, depth + 0.016, dx],
                ],
                p.cap,
                false,
            );
        }
        mass(
            bevel,
            [
                [0.57, 0.22, 0.36, -0.29],
                [0.86, 0.2, 0.34, -0.31],
                [0.94, 0.145, 0.26, -0.342],
            ],
            p.shade,
        );
        plate(
            [
                [-0.415, 0.68],
                [0.085, 0.68],
                [0.048, 0.75],
                [-0.19, 0.865],
                [-0.337, 1],
                [-0.41, 0.98],
            ],
            0.145,
            -0.04,
        );
        return;
    }
    // A long occupied bar over an arcade. Three tall portals are cut out of
    // the frontage; a second set of ribs shows their depth on the side view.
    const width = w * 0.92,
        span = width / 3;
    for (let i = 0; i < 3; i++) {
        const cx = x + (i - 1) * span;
        const crown = h * 0.196,
            cut = [
                [-span / 2, crown + 0.16],
                [span / 2, crown + 0.16],
            ];
        for (let j = 0; j <= 14; j++) {
            const a = (j * Math.PI) / 14;
            cut.push([Math.cos(a) * span * 0.5, Math.sin(a) * crown]);
        }
        k.put(section(cut, d * 0.61), cx, y(0.245), z, p.stone, opt);
        for (const dz of [-0.32, 0.32])
            k.put(vault(span, crown, span * 0.12, d * 0.075), cx, y(0.245), z + d * dz, p.cap, opt);
    }
    for (const dx of [-0.46, -0.153, 0.153, 0.46]) {
        mass(
            bevel,
            [
                [0, 0.067, 0.79, dx],
                [0.29, 0.064, 0.76, dx],
            ],
            p.stone,
            false,
        );
    }
    mass(
        bevel,
        [
            [0.435, 0.96, 0.82],
            [0.67, 0.96, 0.82],
            [0.712, 0.8, 0.68],
        ],
        p.stone,
    );
    mass(bevel, [
        [0.68, 0.35, 0.59, -0.224],
        [0.86, 0.35, 0.59, -0.224],
        [0.916, 0.25, 0.47, -0.24],
        [1, 0.165, 0.36, -0.244],
    ]);
    mass(
        rounded,
        [
            [0.679, 0.27, 0.54, 0.22],
            [0.821, 0.27, 0.54, 0.22],
            [0.857, 0.185, 0.43, 0.22],
        ],
        p.plaster,
    );
}
