import office from "../../airmail/game/records/office_precinct.json";

// Use the same squared-off ends as the asphalt meshes in streets(). Expand each
// carriageway by the whole footing so a centre on its boundary is a legal site.
function roadReserves(setback) {
    const reserves = [];
    for (const { width, path } of office.roads) {
        for (let i = 1; i < path.length; i++) {
            const [ax, az] = path[i-1], [bx, bz] = path[i];
            const length = Math.hypot(bx-ax, bz-az);
            if (!length) continue;
            const ux = (bx-ax)/length, uz = (bz-az)/length;
            const x = (ax+bx)/2, z = (az+bz)/2;
            const along = length/2 + width/4 + setback, across = width/2 + setback;
            const corners = [[-along, across], [along, across], [along, -across], [-along, -across]]
                .map(([s,t]) => [x+s*ux+t*uz, z+s*uz-t*ux]);
            reserves.push({
                corners,
                contains(px, pz) {
                    return Math.abs((px-x)*ux + (pz-z)*uz) < along-1e-7 &&
                        Math.abs((px-x)*uz - (pz-z)*ux) < across-1e-7;
                },
            });
        }
    }
    return reserves;
}

function vergeSurvey(setback) {
    const roads = roadReserves(setback);
    const occupied = (x, z) => roads.some(r => r.contains(x, z));
    const edges = roads.flatMap(r => r.corners.map(([x,z], i) => {
        const [bx,bz] = r.corners[(i+1)%4];
        return { x, z, dx:bx-x, dz:bz-z };
    }));
    // The closest legal point is either a perpendicular foot on an exposed
    // kerb or a corner of the union, including where two different streets meet.
    const corners = roads.flatMap(r => r.corners).filter(([x,z]) => !occupied(x,z));
    for (const [i,a] of edges.entries()) for (const b of edges.slice(i+1)) {
        const det = a.dx*b.dz - a.dz*b.dx;
        if (Math.abs(det) < 1e-8) continue;
        const dx = b.x-a.x, dz = b.z-a.z;
        const t = (dx*b.dz-dz*b.dx)/det, u = (dx*a.dz-dz*a.dx)/det;
        if (t <= 0 || t >= 1 || u <= 0 || u >= 1) continue;
        const x = a.x+t*a.dx, z = a.z+t*a.dz;
        if (!occupied(x,z)) corners.push([x,z]);
    }
    return (x, z) => {
        if (!occupied(x,z)) return [x,z];
        let nearest, distanceSquared = Infinity;
        function consider(px, pz) {
            const d = (px-x)**2 + (pz-z)**2;
            if (d < distanceSquared) {
                nearest = [px,pz];
                distanceSquared = d;
            }
        }
        for (const e of edges) {
            const t = ((x-e.x)*e.dx+(z-e.z)*e.dz)/(e.dx**2+e.dz**2);
            if (t < 0 || t > 1) continue;
            const px = e.x+t*e.dx, pz = e.z+t*e.dz;
            if (!occupied(px,pz)) consider(px,pz);
        }
        for (const [px,pz] of corners) consider(px,pz);
        return nearest;
    };
}

// Plinths include the flared cobalt skirt and its 160 mm wide paving course.
export const civicVerge = vergeSurvey(1.20);
export const expressVerge = vergeSurvey(1.38);
