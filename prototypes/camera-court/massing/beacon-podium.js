import { paint } from "./kit.js";
import { chamfer, oval, shell } from "./sections.js";
import { finish } from "./architectural-finishes.js";

export function beaconPodium(k, site, opt) {
    const { x, z, w, d, h, base = 0 } = site;
    const height = h - base, storey = 3.75;
    const seat = base + storey * Math.round(height * .075 / storey);
    const hallRoof = seat + 2 * storey;
    const glazed = { ...opt, floors: true }, stone = { ...opt, surface: finish.limestone };
    const rimX = w * .486, rimZ = d * .478;
    const hallW = w * .585, hallD = d * .61;

    // The last complete window bay ends under a limestone cornice. Its upper surface is
    // a walk-around ledge, with the two-storey observation hall set back from all four fins.
    const drum = [
        [base, w * .93, d * .92],
        [seat - .53, w * .93, d * .92],
    ];
    const cornice = [
        drum[1],
        [seat - .44, w * .939, d * .929],
        [seat - .22, w * .948, d * .937],
        [seat - .14, 2 * rimX, 2 * rimZ],
        [seat - .045, 2 * rimX, 2 * rimZ],
        [seat, 2 * rimX - .09, 2 * rimZ - .09],
        [seat, hallW, hallD],
    ];
    const hall = [cornice.at(-1), [hallRoof, hallW, hallD]];
    k.put(shell(oval, drum, storey, false), x, 0, z, paint.stone, glazed);
    k.put(shell(oval, cornice, storey, false), x, 0, z, paint.stone, stone);
    k.put(shell(oval, hall), x, 0, z, paint.stone, glazed);

    // Size the toes against the inscribed ellipse of the actual 24-sided coping.
    // Even the corner farthest from the centre keeps a strip of exposed stone outside it.
    const offset = .20 * d, footDepth = .096 * d;
    const endZ = (offset + footDepth / 2) / (rimZ - .045);
    const insetRadius = Math.cos(Math.PI / oval.length);
    const toe = (rimX - .045) * Math.sqrt(insetRadius ** 2 - endZ ** 2) - .24;
    const heel = toe - .113 * w;
    // Each cross-section gives elevation, inner and outer X, and full depth.
    const fin = [
        [seat - .016, heel, toe, footDepth],
        [seat + .12, heel, toe, footDepth],
        [seat + .24, heel + .04, toe - .065, footDepth - .13],
        [seat + .53, heel + .11, toe - .20, d * .082],
        [hallRoof, heel + .08, toe - .024 * w, d * .082],
        [base + .17 * height, .222 * w, .348 * w, d * .082],
        [base + .315 * height, .115 * w, .253 * w, d * .082],
        [base + .37 * height, .086 * w, .226 * w, d * .082],
        [base + .51 * height, .069 * w, .157 * w, d * .082],
        [base + .70 * height, .071 * w, .126 * w, d * .082],
        [base + .737 * height, .074 * w, .210 * w, d * .082],
        [base + .755 * height, .078 * w, .232 * w, d * .082],
    ];
    for (const side of [-1, 1]) {
        const rows = fin.map(([y, inner, outer, depth]) => [y, outer - inner, depth, side * (inner + outer) / 2]);
        for (const dz of [-offset, offset]) {
            k.put(shell(chamfer, rows), x, 0, z + dz, paint.cap, stone);
        }
    }
}
