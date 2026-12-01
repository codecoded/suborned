import * as T from "three";

// Four bays over two storeys. RGB is a daylight elevation. Alpha gives Godot a
// glass mask so the panes reflect separately from the sill and stone spandrel.
export function facadeMaterial() {
    const w = 512, h = 256, rgba = new Uint8Array(w * h * 4);
    const panes = [
        [45,72,78], [67,76,75], [54,75,84], [73,88,88],
        [74,84,86], [50,73,80], [76,75,64], [53,70,78],
    ];
    const shades = [.12,.37,.0,.18,.04,.0,.29,.12];
    for (let y = 0; y < h; y++) {
        for (let x = 0; x < w; x++) {
            const bay = Math.floor(x / 128), row = Math.floor(y / 128);
            const u = (x % 128 + .5) / 128, v = (y % 128 + .5) / 128;
            const id = bay + 4 * row;
            const head = .80, sill = .24, left = .055, right = .945;
            const relief = Math.min(u - left, right - u, v - sill, head - v);
            let r = 248, g = 242, b = 230, mask = 0;
            if (relief > 0) {
                const t = (v - sill) / (head - sill);
                const pane = u < .52 ? 0 : 1;
                const horizon = .5 + .5 * Math.tanh((t - .43 - pane * .075) * 9);
                const base = panes[id];
                r = 12 + base[0] + 53 * horizon;
                g = 18 + base[1] + 62 * horizon;
                b = 20 + base[2] + 68 * horizon;
                mask = 255;
                if (t > 1 - shades[id]) {
                    const slat = (Math.floor(y / 3) % 2) * 7;
                    r = 156 + slat; g = 130 + slat; b = 99 + slat;
                    mask = 150;
                }
                const jambShade = Math.min(1, relief * 27);
                r *= .53 + .47 * jambShade; g *= .55 + .45 * jambShade; b *= .58 + .42 * jambShade;
                if (Math.abs(u - .52) < .012 || Math.abs(t - .80) < .014) {
                    r = 171; g = 166; b = 144; mask = 70;
                }
            } else if (relief > -.015) {
                r = 101; g = 92; b = 78;
            } else {
                const reveal = Math.max(0, 1 - Math.abs(v - .186) * 45);
                const hem = Math.max(0, 1 - Math.abs(v - .212) * 88);
                const joint = Math.max(0, 1 - Math.min(u, 1-u) * 100);
                r += 7 * hem - 62 * reveal - 27 * joint;
                g += 10 * hem - 63 * reveal - 29 * joint;
                b += 13 * hem - 59 * reveal - 28 * joint;
            }
            const i = (y * w + x) * 4;
            rgba[i] = Math.min(255,r); rgba[i+1] = Math.min(255,g);
            rgba[i+2] = Math.min(255,b); rgba[i+3] = mask;
        }
    }
    const map = new T.DataTexture(rgba,w,h,T.RGBAFormat);
    map.name = "Harbour daylight bays";
    map.colorSpace = T.SRGBColorSpace;
    map.wrapS = map.wrapT = T.RepeatWrapping;
    map.generateMipmaps = true;
    map.minFilter = T.LinearMipmapLinearFilter;
    map.magFilter = T.LinearFilter;
    map.needsUpdate = true;
    return new T.MeshStandardMaterial({map,vertexColors:true,roughness:.55,metalness:.06});
}
