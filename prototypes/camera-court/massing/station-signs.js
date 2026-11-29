import * as T from "three";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";
import { platforms, lineOf, interchange } from "./city-rail.js";

import { broadcast, tidal, zephyr } from "./three-districts.js";

// All enamel platform signs use one texture and one draw. Each face has
// correctly oriented lettering when read from the train or the concourse.
export function stationSigns(scene) {
    const canvas = document.createElement("canvas");
    canvas.width = 1024;
    canvas.height = 1024;
    const c = canvas.getContext("2d"),
        geometries = [];
    const columns = 2,
        tileW = 512,
        tileH = 128;
    const addresses = platforms.map((s) => {
        const line = lineOf(s),
            other = interchange(s),
            crown = s.area === "crown";
        return {
            name: s.name,
            line:
                line.name.toUpperCase() +
                " LINE" +
                (other ? "   •   CHANGE FOR " + lineOf(other).name.toUpperCase() : ""),
            color: line.color,
            x: s.x + (crown ? (s.inward > 0 ? -12.4 : 12.4) : 10),
            y: line.height + (crown ? 3.69 : 2.93),
            z: s.z + s.inward * (crown ? 6.05 : 6.4),
            width: 5.9,
        };
    });
    for (const [q, x, y, z, wide] of [
        [broadcast, 0, 12.25, -7.32, 7.8],
        [tidal, 4, 12.62, -16.8, 7.4],
        [zephyr, 20.8, 6.11, 3.85, 6.5],
    ]) {
        addresses.push({
            name: q.landmark,
            line: q === zephyr ? "ATOMIC ROCKET FERRY  •  TICKETS" : q.name.toUpperCase(),
            color: "#dd9169",
            x: q.origin[0] + x,
            y,
            z: q.origin[1] + z,
            width: wide,
        });
    }
    addresses.push({
        name: "The First Zephyr",
        line: "RETIRED PASSENGER AIRSHIP",
        color: "#c39864",
        x: zephyr.origin[0] - 16.46,
        y: 1.68,
        z: zephyr.origin[1] + 13,
        width: 3.55,
        yaw: Math.PI / 2,
    });
    for (const [i, s] of addresses.entries()) {
        const x = (i % columns) * tileW,
            y = Math.floor(i / columns) * tileH;
        c.fillStyle = "#284643";
        c.fillRect(x, y, tileW, tileH);
        c.strokeStyle = "#e1cda6";
        c.lineWidth = 3;
        c.strokeRect(x + 3, y + 3, tileW - 6, tileH - 6);
        c.fillStyle = s.color;
        c.fillRect(x + 8, y + 8, 12, tileH - 16);
        c.font = "bold 23px sans-serif";
        c.fillStyle = "#e8d3a6";
        c.fillText(s.line, x + 33, y + 39, 450);
        c.font = "bold 46px Georgia, serif";
        c.fillStyle = "#fff6db";
        c.fillText(s.name, x + 32, y + 94, 449);
        for (const face of [-1, 1]) {
            const mesh = new T.PlaneGeometry(s.width, s.width / 4),
                uv = mesh.attributes.uv;
            for (let j = 0; j < uv.count; j++)
                uv.setXY(
                    j,
                    (x + 1 + uv.getX(j) * (tileW - 2)) / 1024,
                    1 - (y + 1 + (1 - uv.getY(j)) * (tileH - 2)) / 1024,
                );
            const yaw = s.yaw || 0;
            mesh.rotateY(yaw + (face < 0 ? Math.PI : 0));
            mesh.translate(s.x + face * Math.sin(yaw) * 0.02, s.y, s.z + face * Math.cos(yaw) * 0.02);
            geometries.push(mesh);
        }
    }
    const texture = new T.CanvasTexture(canvas);
    texture.colorSpace = T.SRGBColorSpace;
    const signs = new T.Mesh(mergeGeometries(geometries), new T.MeshBasicMaterial({ map: texture, toneMapped: false }));
    geometries.forEach((g) => g.dispose());
    signs.matrixAutoUpdate = false;
    scene.add(signs);
}
