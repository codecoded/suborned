import { writeFileSync } from "node:fs";
import { Vector3 } from "three";
import { riserCount } from "./stair-plan.js";
import { heights, lifts, stairs, start, masses, ticketHall, sites, signalCrossings, tactileLandings, office, civic, canStand, floorNames, surfaces, plots } from "./plan.js";
import { terraces, streetTops, streetHeight } from "./terraces.js";
import { regions } from "./rail-precincts.js";
import { quarters, pools, tidal, lidoPlanting } from "./three-districts.js";
import { crownArcOrigin } from "./crown-square.js";
import { connections, lineOf, lines } from "./city-rail.js";
import { createSkytrain } from "./skytrain-service.js";
import { carriagePitch, forecourtBeds } from "./skytrain-route.js";
import { localTowers, skylineSites } from "./tower-sites.js";
import { cafeMass, diningApron, tables, cafeBorder, edgeLights, patioBeds } from "./cafe-plan.js";
import { cafeSightBoxes } from "./corner-cafe.js";
import { cropAisle, gardenBeds } from "./orbit-plan.js";
import { surveyBounds } from "./survey-camera.js";
import { outlooks } from "./landmark-views.js";
import { walkLens, openingView, startingFocus } from "./view.js";

function floorGrid(bounds, level, step) {
    const [x, z, w, h] = bounds;
    const rows = [];
    for (let iz = 0; iz <= Math.ceil(h / step); iz++) {
        const spans = [];
        let open = false;
        for (let ix = 0; ix <= Math.ceil(w / step) + 1; ix++) {
            const clear = ix <= Math.ceil(w / step) && canStand(x + ix * step, z + iz * step, level);
            if (clear !== open) {
                spans.push(ix);
                open = clear;
            }
        }
        rows.push(spans);
    }
    return { step, rows };
}
function service(line) {
    const count = Math.ceil(line.length / 1.5);
    const shape = Array.from({ length: count + 1 }, (_, i) => {
        const p = line.pose((line.length * i) / count);
        return [p.x, p.z, p.heading];
    });
    const ticks = Math.ceil(line.period * 4);
    const schedule = Array.from({ length: ticks }, (_, i) => {
        const s = line.state((line.period * i) / ticks);
        return [s.distance, s.door > 0.8 ? line.stops.indexOf(s.stop) : -1, s.door];
    });
    return {
        id: line.id,
        name: line.name,
        color: line.color,
        height: line.height,
        period: line.period,
        length: line.length,
        closed: line.id === "civic",
        stops: line.stops.map(({ name, area, at, x, z }) => ({ name, area: area || "civic", at, track: [x,z] })),
        shape,
        schedule,
    };
}
function crossingLandings(c) {
    // Work in crossing-local coordinates, with +Z across the road and +X along the kerb.
    const [ax, az] = c.axis === "x" ? [1,0] : [0,1];
    const heads = [-1,1].map(side => {
        const kerb = [c.at[0]+side*ax*c.span/2,c.at[1]+side*az*c.span/2];
        const tactile = tactileLandings.some(([x,z]) => Math.hypot(x-kerb[0],z-kerb[1])<.1);
        const along = side*(c.span/2+(tactile ? 1.84 : .92));
        const shoulder = side*(c.width/2+.48), edge = side*(c.width/2-.12);
        for (const offset of [shoulder,-shoulder,edge,-edge,0]) {
            const x = c.at[0]+along*ax+offset*az, z = c.at[1]+along*az-offset*ax;
            const clear = Array.from({length:12},(_,i) => {
                const a = i*Math.PI/6, px = x+.72*Math.cos(a), pz = z+.72*Math.sin(a);
                return canStand(px,pz,0) && streetHeight(px,pz)<.02;
            }).every(Boolean);
            if (clear) return [offset,along];
        }
        throw Error(`No clear pavement for the signal at ${kerb.join(", ")}`);
    });
    return {...c, heads};
}

export function writeLayout(path) {
    const records = terraces[0];
    const [left, back, width, depth] = records.rect;
    // Carry the 1.2 m pavement joints through the approach. Two clear courses
    // beyond the toe meet the ordinary sidewalk before its kerb.
    const toe = back + depth + records.flights[0].length;
    const approachEnd = (Math.ceil(toe/1.2)+2)*1.2;
    const recordsCourt = [left-.65, back-.65, width+1.30, approachEnd-back+1.30];
    const data = {
        surveyBounds,
        crossings: signalCrossings.map(crossingLandings),
        tactileLandings,
        outlooks: [...outlooks, { name: "Tramworks Lane", camera: {
            focus: [-48.70, 2.44, 26.34], yaw: 150, pitch: 3.0, distance: 10.20, bias: 0.8, minimumDistance: 2,
        } }, ...[
            ["Records Steps", [-.45,1.42,-1.55], -23.73,16.16,9.70],
            ["Meridian Booking Windows", [-49.58,1.16,-3.14], 21.4,11.4,7.65],
            ["Cafe Terrace", [-67.2,1.35,-8.65], 51.8,15.2,10.2],
            ["Orbit Crossing", [-25.2,.82,-10.1], -102,23,17.8],
            ["Records Control", [civic.controlCabinet.rect[0]+1.25,.84,civic.controlCabinet.stand[1]], -121,14,6.8],
            ["Hanging Gardens", [-65.8,4.8,-15.5], 29.0,12.8,24.3],
            ["Planted Promenade", [-69.9,9.65,-23.1], 47.0,15.3,18.5],
            ["Atlas Daily", [-58.50,.86,-24.03], 32.89,18.76,8.36],
            ["Lido Poolside", [28.77,.69,126.86], -44.58,20.21,12.48],
            ["Quay Exchange", [-35.925,15.27,-1.725], -67.74,4.08,14.49],
        ].map(([name,focus,yaw,pitch,distance]) => ({name,camera:{focus,yaw,pitch,distance,bias:0,minimumDistance:3}}))],
        streetTops,
        decks: surfaces.slice(1),
        heights,
        floorNames,
        lifts,
        stairs: stairs.map(f => ({ ...f, risers: riserCount(heights[f.b.level]-heights[f.a.level]) })),
        start,
        masses, controlCabinet: civic.controlCabinet,
        ticketHall,
        cafe: cafeMass,
        cafeSightBoxes: cafeSightBoxes(cafeMass),
        // The Harbour café wraps around the Unity mast site. Keep its base
        // outside the terrace inlay at the same street frontage.
        squareMast: [Math.max(office.squareMast[0], diningApron.center[0] + diningApron.width/2 + .55), office.squareMast[1]],
        cafeTables: tables,
        paving: {
            bounds: [-92, -50, 200, 96],
            publicCourts: {records: recordsCourt, exchange: [-64.8,-28.8,13.2,11.4]},
            plots, diningApron, cafeBorder, edgeLights, cropAisle, tables: tables.map(({ x, z }) => [x, z]),
            planters: [["cafe", patioBeds], ["station", forecourtBeds], ["garden", gardenBeds]].flatMap(
                ([area, beds]) => beds.map(([x, z, w, d]) => ({ area, rect: [x-w/2, z-d/2, w, d] }))
            ),
            poolEdges: pools.map(ring => ring.map(([x,z]) => [x+tidal.origin[0],z+tidal.origin[1]])),
            clockArc: crownArcOrigin,
        },
        sites,
        terraces: terraces.map(({ rect, h, flights }) => ({ rect, h, flights })),
        towers: [...localTowers, ...skylineSites],
        lens: walkLens,
        opening: openingView,
        focus: startingFocus(new Vector3()).toArray(),
        regions: regions.map(({ id, bounds }) => ({
            id,
            bounds,
            floors: heights.map((_, level) => floorGrid(bounds, level, id === "civic" && level === 0 ? 0.5 : 1)),
        })),
        lidoGarden: {origin:tidal.origin, ...lidoPlanting},
        quarters: quarters.map(({ id, name, landmark, places, camera, entry, loops }) => ({
            id,
            name,
            landmark,
            places,
            camera,
            entry,
            loops,
        })),
        rail: lines.map(service),
        railTransfers: connections.map(pair => pair.map(stop => ({ line: lineOf(stop).id, stop: stop.name }))),
        trains: createSkytrain().trains.map((t) => [t.line.id, t.offset]),
        carriagePitch,
    };
    writeFileSync(
        path,
        JSON.stringify(data, (_key, v) => (typeof v === "number" ? Math.round(v * 10000) / 10000 : v)),
    );
}
