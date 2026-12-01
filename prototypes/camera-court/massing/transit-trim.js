// A repeating lengthwise trim sheet for public metalwork. RGB is the pigment;
// alpha is the proportion of exposed metal, from enamel or rubber to polished nickel.
import * as T from "three";
import stock from "./rail-stock.json" with { type: "json" };

const WIDTH = 512, HEIGHT = 256;
const GRIP = 0, POST = 1, FASCIA = 2, TREAD = 3, GOLD_CASE = 4, GOLD_RIB = 5, CHROME = 6;
// The sill grooves run across the sheet. One quarter of their old strip is
// sufficient. The other quarters hold the lift finishes, each with a filtering gutter.
const PANEL = WIDTH / 4, GUTTER = 4;
export const grip = (metres) => ({ trim: GRIP, repeats: metres / 2.6 });
export const stanchion = { trim: POST, repeats: 1 };
export const fascia = (metres) => ({ trim: FASCIA, repeats: metres / 1.55 });
export const tread = { trim: TREAD, repeats: 1 };
export const joint = { trim: GRIP, repeats: 0, endPiece: true };
export const liftFinish = {
    case: { trim: GOLD_CASE }, rib: { trim: GOLD_RIB }, globe: { trim: CHROME },
};
const silver = [184, 198, 199, 220], nickel = [123, 145, 149, 192];
const enamel = [53, 123, 120, 22], dark = [29, 53, 56, 14];
const bronze = [169, 137, 94, 193], pearl = [213, 212, 189, 28];
const satin = [146, 158, 153, 157];
const gilding = [229, 178, 93, 215], paleGold = [241, 209, 144, 239];
const champagne = [224, 201, 154, 209];
const brass = [189, 134, 62, 225], reveal = [110, 76, 43, 198], chrome = [205, 210, 210, 255];

function finish(row, x, y) {
    if (row === GRIP) {
        // Drawn nickel tube, with a narrow warm ferrule and a graphite joint.
        const joint = Math.min(x, 1 - x);
        if (joint < .005) return [65,60,53,130];
        if (joint < .014) return bronze;
        if (joint < .028) return [160,154,141,199];
        return [198,194,183,207];
    }
    if (row === POST) {
        if (x < .018) return [69,64,55,112];
        if (x < .044 || x > .955) return [206,202,188,219];
        if (x < .063) return [150,129,96,192];
        const rolled = Math.exp(-Math.pow((y-.34)/.105,2));
        return [161+25*rolled,156+25*rolled,144+24*rolled,185];
    }
    if (row === FASCIA) {
        // A rolled skirt with a recessed kick strip and a thin plated top bead.
        if (y < .065 || (y > .19 && y < .22)) return dark;
        if (y < .13 || y > .88) return silver;
        if ((y > .13 && y < .16) || (y > .80 && y < .82)) return bronze;
        if (y < .31) return nickel;
        if (x < .005 || x > .995) return [37, 83, 83, 28];
        if (y > .72 && y < .755) return pearl;
        return enamel;
    }
    if (row === GOLD_CASE) {
        if (y < .075 || (y > .22 && y < .26)) return reveal;
        if (y < .15 || y > .88) return paleGold;
        if (y < .31) return brass;
        return gilding;
    }
    if (row === GOLD_RIB) {
        // The posts are drawn brass. A turned collar terminates each upright.
        if (x < .018 || x > .982) return reveal;
        if (x < .07 || x > .93) return paleGold;
        return champagne;
    }
    if (row === CHROME) return chrome;
    // Machined threshold with broad slip-resistant channels and two plain margins.
    if (y < .045) return pearl;
    if (y < .09 || y > .91) return nickel;
    const groove = (y * 8) % 1;
    return groove < .17 ? dark : groove < .27 ? silver : satin;
}

let sheet;
// Developed lengths and widths of a grip, standard, fascia, sill and lift pressings.
const profileMetres = [[2.6,.28],[1.,.27],[1.55,.38],[1.88,1.03],[8.8,.32],[16.,.38],[3.27,1.64]];

function toolMarks(profile, source) {
    const [length, breadth] = profileMetres[profile];
    const alongPixels = profile < TREAD ? WIDTH : PANEL-2*GUTTER;
    // Average the source across each output footprint before putting it on a long lift upright.
    // Keep the across-grain resolution when only the length needs downsampling.
    const step = (span, count, limit) => Math.min(limit, 2**Math.ceil(Math.log2(Math.max(1,span*stock.pixelsPerMetre/count))));
    const sx = step(length, alongPixels, 32), sy = step(breadth, 53, 16);
    const w = stock.width/sx, h = stock.height/sy;
    const samples = new Float32Array(w*h);
    for (let y=0; y<stock.height; y++) {
        for (let x=0; x<stock.width; x++) {
            samples[Math.floor(y/sy)*w+Math.floor(x/sx)] += (source[y*stock.width+x]-128)/(96*sx*sy);
        }
    }
    return (along, across) => {
        const x = along*length*stock.pixelsPerMetre/sx, y = across*breadth*stock.pixelsPerMetre/sy;
        const i = Math.floor(x)%w, j = Math.floor(y)%h, next = (i+1)%w;
        const u = x-Math.floor(x), v = y-Math.floor(y);
        const top = (1-u)*samples[j*w+i]+u*samples[j*w+next];
        const row = (j+1)%h*w;
        return (1-v)*top+v*((1-u)*samples[row+i]+u*samples[row+next]);
    };
}

export function trimTexture() {
    if (sheet) return sheet;
    const rgba = new Uint8Array(WIDTH * HEIGHT * 4);
    const decode = name => Uint8Array.from(atob(stock[name]), c => c.charCodeAt(0));
    const nickelStock = decode("nickel");
    const metal = profileMetres.map((_, i) => i === CHROME ? null : toolMarks(i, nickelStock));
    const lacquer = toolMarks(FASCIA, decode("enamel"));
    for (let j = 0; j < HEIGHT; j++) {
        const row = Math.floor(j / 64);
        // Guard texels keep neighbouring trims out of the filtered profile.
        const y = T.MathUtils.clamp(((j % 64) - 5) / 53, 0, 1);
        for (let i = 0; i < WIDTH; i++) {
            const x = (i + .5) / WIDTH;
            const panel = Math.floor(i / PANEL);
            const profile = row === TREAD ? TREAD + panel : row;
            const along = row === TREAD ? T.MathUtils.clamp((i % PANEL - GUTTER) / (PANEL - 1 - 2 * GUTTER), 0, 1) : x;
            const ink = finish(profile, along, y);
            const impression = profile === CHROME ? 0 : profile === FASCIA && ink[3] < 45
                ? 11*lacquer(along,y) : 19*metal[profile](along,y);
            const offset = (j * WIDTH + i) * 4;
            for (let c = 0; c < 3; c++) rgba[offset + c] = Math.round(T.MathUtils.clamp(ink[c]+impression,0,255));
            rgba[offset + 3] = ink[3];
        }
    }
    sheet = new T.DataTexture(rgba, WIDTH, HEIGHT, T.RGBAFormat);
    sheet.colorSpace = T.SRGBColorSpace;
    sheet.wrapS = T.RepeatWrapping;
    sheet.generateMipmaps = true;
    sheet.minFilter = T.LinearMipmapLinearFilter;
    sheet.magFilter = T.LinearFilter;
    sheet.needsUpdate = true;
    return sheet;
}

function panelUV(uv, i, profile, along, across) {
    const x = (profile - TREAD) * PANEL + GUTTER + .5 + (PANEL - 1 - 2 * GUTTER) * along;
    uv.setXY(i, x / WIDTH, (TREAD * 64 + 5.5 + 53 * across) / HEIGHT);
}

// Keep the mill profile across the part and repeat couplings along its length.
// Cylinder UVs survive rotation onto the actual rail, including sloped flights.
export function trimUV(geo, opt) {
    const uv = geo.attributes.uv;
    for (let i = 0; i < uv.count; i++) {
        let u = uv.getX(i), v = uv.getY(i);
        if (opt.endPiece) {
            uv.setXY(i, .36 + .08 * u, (5.5 + 53 * v) / HEIGHT);
            continue;
        }
        if (opt.trim >= TREAD) {
            const cap = Math.abs(geo.attributes.normal.getY(i)) > .85;
            if (opt.sillDepth) {
                u = geo.attributes.position.getX(i) / opt.sillWidth + .5;
                v = T.MathUtils.clamp(geo.attributes.position.getZ(i) / opt.sillDepth + .5, 0, 1);
            }
            if (opt.trim === GOLD_RIB) [u, v] = [v, u];
            const floor = cap && opt.floorCap && geo.attributes.normal.getY(i) > 0;
            panelUV(uv, i, floor ? TREAD : opt.trim, u, cap && !floor && opt.trim === GOLD_CASE ? .61 : v);
            continue;
        }
        const tube = (opt.trim === GRIP && !opt.ring) || opt.trim === POST;
        const cap = opt.trim === FASCIA && Math.abs(geo.attributes.normal.getY(i)) > .85;
        if (cap) {
            if (geo.attributes.normal.getY(i) < 0)
                panelUV(uv, i, TREAD, u, .02);
            else uv.setXY(i, .15 + .65 * u, (FASCIA * 64 + 34) / HEIGHT);
            continue;
        }
        const along = (tube ? v : u) * opt.repeats;
        uv.setXY(i, along, (opt.trim * 64 + 5.5 + 53 * (tube ? u : v)) / HEIGHT);
    }
}

export function transitFinish() {
    const m = new T.MeshStandardMaterial({ map: trimTexture(), vertexColors: true, metalness: .08, roughness: .72 });
    m.onBeforeCompile = shader => {
        shader.fragmentShader = shader.fragmentShader.replace("#include <map_fragment>", `
            float exposedMetal = -1.;
            if (vMapUv.y >= 0.) {
                vec4 ink = texture2D(map, vMapUv);
                diffuseColor.rgb *= ink.rgb;
                exposedMetal = ink.a;
            }`)
            .replace("#include <color_fragment>", `
                if (exposedMetal < 0.) {
                    #include <color_fragment>
                }`)
            .replace("#include <metalnessmap_fragment>",
                "#include <metalnessmap_fragment>\nif (exposedMetal >= 0.) metalnessFactor = .78 * exposedMetal;")
            .replace("#include <roughnessmap_fragment>",
                "#include <roughnessmap_fragment>\nif (exposedMetal >= 0.) roughnessFactor = .36 - .135 * exposedMetal;");
    };
    return m;
}
