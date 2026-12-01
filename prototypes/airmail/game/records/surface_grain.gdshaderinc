// Channel data stays linear. Each 224-texel swatch has 16 wrapping texels on every edge.
uniform sampler2D grain_sheet : filter_linear_mipmap_anisotropic, repeat_disable;

vec4 material_grain(int kind, vec2 metres) {
    vec2 cell = vec2(1., 0.), repeat_metres = vec2(.42);
    float mean_rough = .46;
    if (kind == 8) {
        cell = vec2(0.); repeat_metres = vec2(.31, .28); mean_rough = .82;
    } else if (kind == 6) {
        cell = vec2(0., 1.); repeat_metres = vec2(1.55, 1.); mean_rough = .71;
    } else if (kind == 9) {
        cell = vec2(1.); repeat_metres = vec2(1.50, .23); mean_rough = .512;
    }
    vec2 tile = metres / repeat_metres;
    // Differentiate before wrapping. Fade to the swatch average before any
    // filtered footprint can reach another material at a coarse mip level.
    vec2 dx = dFdx(tile) * 224., dy = dFdy(tile) * 224.;
    float footprint = max(length(dx), length(dy));
    vec4 average = vec4(.5, .5, .5, mean_rough);
    if (footprint >= 24.) return average;
    float scale = min(1., 12. / max(footprint, .001)) / 512.;
    vec2 uv = (cell * 256. + 16. + fract(tile) * 224.) / 512.;
    return mix(textureGrad(grain_sheet, uv, dx * scale, dy * scale), average,
               smoothstep(10., 24., footprint));
}
