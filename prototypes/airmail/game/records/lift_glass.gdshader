shader_type spatial;
render_mode cull_disabled, depth_draw_never, unshaded;
uniform sampler2D neighbourhood : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 place;
varying vec3 facing;

void vertex() {
    place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    facing = MODEL_NORMAL_MATRIX * NORMAL;
}
void fragment() {
    vec3 n = normalize(facing);
    vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
    vec3 r = reflect(-eye, n);
    float edge = 1.0 - abs(dot(n, eye));
    float fresnel = edge * edge * edge;
    vec2 panorama = vec2(atan(r.z, r.x) / TAU + .5, acos(clamp(r.y, -.9999, .9999)) / PI);
    vec3 reflection = textureLod(neighbourhood, panorama, 2.2).rgb;
    // Two sandblasted bands at waist height on each served landing. Clear space
    // between the marks and filtered line widths keep the rider visible as we orbit.
    float blur = max(.006, fwidth(UV.y) * .65);
    float lines = (1. - smoothstep(.016, .016 + blur, abs(UV.y - 1.04)))
                + (1. - smoothstep(.007, .007 + blur, abs(UV.y - 1.12)));
    float pane = fract(UV.x * 6.);
    float etch = clamp(lines, 0., 1.) * smoothstep(.12, .18, pane)
               * (1. - smoothstep(.79, .85, pane)) * (1. - smoothstep(.045, .15, blur));
    float sky = smoothstep(.01, .28, r.y) * (1. - smoothstep(.4, .77, r.y));
    vec2 azimuth = r.xz / max(length(r.xz), .001);
    float window = smoothstep(.88, .985, dot(azimuth, vec2(.832, -.555)));
    ALBEDO = mix(vec3(.31, .33, .34), reflection * .90 + vec3(.14, .16, .18) * sky, .64 + .32 * fresnel);
    ALBEDO = mix(ALBEDO, vec3(.69, .84, .85), window * .68);
    ALBEDO = mix(ALBEDO, vec3(.74, .84, .78), etch * .83);
    ALPHA = clamp(.072 + .40 * fresnel + .075 * sky + .19 * window + .39 * etch, .04, .70);
}
