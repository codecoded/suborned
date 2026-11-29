import * as T from "three";

// A reflected sky band and a shaded window head share the same tiny atlas on
// every occupied storey. Mipmaps average the glazing at skyline distances.
export function facadeMaterial() {
    const w = 128,
        h = 64,
        rgba = new Uint8Array(w * h * 4);
    for (let y = 0; y < h; y++)
        for (let x = 0; x < w; x++) {
            const u = x / w,
                v = y / h;
            let r = 255,
                g = 255,
                b = 255;
            if (v > 0.27 && v < 0.76 && u > 0.07 && u < 0.96) {
                const sky = (v - 0.27) / 0.49;
                r = 91 + 46 * sky + 7 * u;
                g = 139 + 41 * sky + 8 * u;
                b = 157 + 40 * sky + 8 * u;
                if (v > 0.69) {
                    r -= 14;
                    g -= 12;
                    b -= 11;
                }
            } else if (v > 0.78 && v < 0.82) {
                r = 225;
                g = 226;
                b = 219;
            }
            const i = (y * w + x) * 4;
            rgba[i] = r;
            rgba[i + 1] = g;
            rgba[i + 2] = b;
            rgba[i + 3] = 255;
        }
    const map = new T.DataTexture(rgba, w, h, T.RGBAFormat);
    map.name = "One occupied storey";
    map.colorSpace = T.SRGBColorSpace;
    map.wrapS = map.wrapT = T.RepeatWrapping;
    map.generateMipmaps = true;
    map.minFilter = T.LinearMipmapLinearFilter;
    map.magFilter = T.LinearFilter;
    map.needsUpdate = true;
    return new T.MeshStandardMaterial({ map, vertexColors: true, roughness: 0.68, metalness: 0.06 });
}
