import * as T from "three";
import { mergeGeometries } from "three/addons/utils/BufferGeometryUtils.js";
import { platforms, lineOf, interchange } from "./city-rail.js";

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
    for (const [i, s] of platforms.entries()) {
        const line = lineOf(s),
            other = interchange(s),
            x = (i % columns) * tileW,
            y = Math.floor(i / columns) * tileH;
        c.fillStyle = "#284643";
        c.fillRect(x, y, tileW, tileH);
        c.strokeStyle = "#e1cda6";
        c.lineWidth = 3;
        c.strokeRect(x + 3, y + 3, tileW - 6, tileH - 6);
        c.fillStyle = line.color;
        c.fillRect(x + 8, y + 8, 12, tileH - 16);
        c.font = "bold 23px sans-serif";
        c.fillStyle = "#e8d3a6";
        c.fillText(
            line.name.toUpperCase() + " LINE" + (other ? "   •   CHANGE FOR " + lineOf(other).name.toUpperCase() : ""),
            x + 33,
            y + 39,
            450,
        );
        c.font = "bold 46px Georgia, serif";
        c.fillStyle = "#fff6db";
        c.fillText(s.name, x + 32, y + 94, 449);
        const signX = s.x + (s.area === "crown" ? (s.inward > 0 ? -12.4 : 12.4) : 10);
        for (const face of [-1, 1]) {
            const mesh = new T.PlaneGeometry(5.9, 1.43),
                uv = mesh.attributes.uv;
            for (let j = 0; j < uv.count; j++)
                uv.setXY(
                    j,
                    (x + 1 + uv.getX(j) * (tileW - 2)) / 1024,
                    1 - (y + 1 + (1 - uv.getY(j)) * (tileH - 2)) / 1024,
                );
            if (face < 0) mesh.rotateY(Math.PI);
            mesh.translate(
                signX,
                line.height + (s.area === "crown" ? 3.69 : 2.93),
                s.z + s.inward * (s.area === "crown" ? 6.05 : 6.4) + face * 0.02,
            );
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
