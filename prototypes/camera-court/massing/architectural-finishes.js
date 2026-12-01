// Stored in the unused alpha channel of opaque Godot sector batches. The same
// paint can belong to porcelain, a cast coping or canvas on different pieces.
export const finish = { plain: 0, limestone: 1, porcelain: 2, enamel: 3, nickel: 4, bronze: 5, render: 6 };
const stationEnamel = {
    exchange: 0x436783, newsroom: 0xa55636, clock_hall: 0x983c32,
    records: 0x526583, records_wing: 0x526583, dispatch: 0x976440,
    Radiogram_House: 0x385a79, Sunset_Lido: 0x427239, Zephyr_Hall: 0xa85c41,
};
const enamelPigments = new Set([0x427239, 0x213e66, 0xcf735a, 0xb95e47, 0x802f2c, 0x52678b, 0x365d68, 0xa9533e, 0x447770]);

export const citrusLeafTints = [0x33582d,0x577c35,0x708d3c,0x496a2b,0x839645];

export function architecturalFinish(p, pigment, kind, geometry, section) {
    if (kind === "alloy") return [finish.nickel, pigment];
    if (kind === "hardware" || !["solid","viaduct","tower","distant"].includes(kind)
        || section === "sidewalk" || section === "carriageway") return [finish.plain, pigment];
    if (section === "Sunset_Lido" && (citrusLeafTints.includes(pigment) || pigment===0xed752e || pigment===0xffad60)) return [7,pigment];
    if (pigment === 0x203c80) return [finish.enamel, pigment];
    if (pigment === 0xc7bfae) return [finish.nickel, pigment];
    if (pigment === 0xbf945a) return [finish.bronze, pigment];
    if (pigment === p.metal) return [finish.nickel, pigment];
    if (pigment === p.brass) return [finish.bronze, pigment];
    if (geometry.type === "ConeGeometry") return [finish.plain, pigment]; // canvas parasol gores
    if (pigment === p.gallery) return [finish.enamel, stationEnamel[section] ?? pigment];
    if (pigment === p.upper || enamelPigments.has(pigment)) return [finish.enamel, pigment];
    if (pigment === p.cap) return [finish.porcelain, pigment];
    if (pigment === p.plaster) return [finish.render, pigment];
    if (pigment === p.stone || pigment === p.shade) return [finish.limestone, pigment];
    return [finish.plain, pigment];
}
