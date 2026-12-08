// Each 512 px cell carries its own wrapped 16 px apron. Keep gradients in
// unwrapped coordinates so a repeat boundary cannot select a distant mip.
uniform sampler2D stock_colour : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D stock_response : filter_linear_mipmap_anisotropic, repeat_disable;
uniform int stock_index : hint_range(0,7) = 0;
uniform float repeat_metres : hint_range(.12,3.) = .6;

void interior_sample(vec2 metres, vec2 offset, out vec3 colour, out vec3 response) {
    vec2 p = metres / repeat_metres;
    vec2 dx = dFdx(p);
    vec2 dy = dFdy(p);
    float pixels = max(length(dx),length(dy))*480.;
    // Once a whole swatch is subpixel, read its own low-frequency centre.
    float far = smoothstep(14.,126.,pixels);
    vec2 within = mix(fract(p+offset),vec2(.5),far);
    vec2 cell = vec2(float(stock_index%4),float(stock_index/4));
    vec2 atlas = vec2(2048.,1024.);
    vec2 uv = (cell*512.+16.+within*480.)/atlas;
    vec2 grad = (480./atlas)*min(1.,96./max(pixels,.001));
    colour = textureGrad(stock_colour,uv,dx*grad,dy*grad).rgb;
    response = textureGrad(stock_response,uv,dx*grad,dy*grad).rgb;
}
