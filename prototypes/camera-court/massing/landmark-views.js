import { quarters } from "./three-districts.js";
import { regionAt } from "./rail-precincts.js";
import { sphereLine, sunsetLine } from "./city-rail.js";
import { stations } from "./skytrain-route.js";
export const outlooks = [
    { name: "Fountain Court", camera: { focus: [-60, 4, -11], yaw: 18, pitch: 22, distance: 30 } },
    { name: "Orbit Gardens", camera: { focus: [49, 5, -16], yaw: -68, pitch: 28, distance: 47 } },
    { name: "Crown Circus", camera: { focus: [-276, 10, -160], yaw: -146, pitch: 23, distance: 44 } },
    { name: "Crown Avenue", camera: { focus: [-165, 47, -169], yaw: 92, pitch: 9, distance: 57, bias: 7, skyTilt: 12 } },
    { name: "Harbour Roofs", camera: { focus: [-132, 143, 52], yaw: 65, pitch: 10, distance: 64, bias: 7, skyTilt: 4 } },
    { name: "Lyric Cinema", camera: { focus: [34, 5.5, -36.6], yaw: -59, pitch: 9, distance: 35, bias: 4 } },
    { name: "Lyric Roofline", camera: { focus: [40.4, 12.7, -42.7], yaw: -53, pitch: 25, distance: 36, bias: 1 } },
    { name: "Lyric Stage Door", camera: { focus: [32.27, 4.136, -67.675], yaw: -147.856, pitch: 12, distance: 3.05, minimumDistance: 1.4 } },
    ...quarters.map((d) => ({ name: d.landmark, camera: d.camera })),
    { name: "Civic Records Porch", camera: { focus: [-3.66, 2.61, -0.42], yaw: 21, pitch: 8, distance: 1.95, bias: 5, minimumDistance: 1.25 } },
    { name: "Crown Arcade", camera: { focus: [-263.8, 7.07, -141.72], yaw: -144, pitch: 6, distance: 6.15, bias: 2.4, minimumDistance: 2 } },
    { name: "Rocket Lane Dispatch", camera: { focus: [-56.82, 24.45, 50.22], yaw: 164, pitch: 6, distance: 7.1, bias: 3, minimumDistance: 2 } },
    { name: "Rocket Lane Terraces", camera: { focus: [-80, 25, 69], yaw: -15, pitch: 9, distance: 37, bias: 1, minimumDistance: 2 } },
    { name: "Broadcast Works", camera: { focus: [-83, 29, -276], yaw: -149, pitch: 23, distance: 54, bias: 1 } },
    { name: "Lido Sun Terraces", camera: { focus: [67, 7.4, 118], yaw: -54, pitch: 11, distance: 30, bias: 1 } },
    { name: "Zephyr Booking Hall", camera: { focus: [-316, 8.3, 186], yaw: 84, pitch: 10, distance: 21, bias: 1 } },
];
export function landmarkPicker(select, look) {
    select.append(...outlooks.map((d, i) => new Option(d.name, i)));
    select.onchange = () => {
        if (select.value === "") return;
        const place = outlooks[+select.value];
        select.value = "";
        look(place);
    };
}
export function areaTitle(el, point) {
    const region = regionAt(point.x, point.z);
    const title = region?.quarter?.name ?? (region?.id === "crown" ? "Crown Circus" : "Civic Records");
    if (el.textContent !== title) el.textContent = title;
}
export function startStation(entry) {
    return entry === "skytrain"
        ? stations[1]
        : entry === "network" || entry === "interchange"
          ? sphereLine.stops.at(-1)
          : entry === "sphere"
            ? sphereLine.stops[0]
            : entry === "sunset"
              ? sunsetLine.stops[0]
              : null;
}
