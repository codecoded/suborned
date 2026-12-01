// The source is a half-metre square of calendered sheet. RG give slope, B roughness and A pigment.
uniform sampler2D marbling : filter_linear_mipmap_anisotropic, repeat_enable;

vec4 linoleum_at(vec2 metres, bool turned, vec2 offset) {
    vec2 uv = metres / .50;
    vec2 dx = dFdx(uv), dy = dFdy(uv);
    vec4 stock = textureGrad(marbling, (turned ? uv.yx : uv) + offset,
            turned ? dx.yx : dx, turned ? dy.yx : dy);
    if (turned) stock.rg = stock.gr;
    return stock;
}
