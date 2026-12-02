shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
uniform sampler2D foliage : source_color, filter_linear_mipmap, repeat_disable;
varying vec3 crown_normal;
varying flat float variation;
void vertex() {
    crown_normal = normalize(MODELVIEW_NORMAL_MATRIX * NORMAL);
    variation = floor(UV2.y*16.) / 3.;
}
void fragment() {
    vec4 sprig = texture(foliage,UV);
    ALPHA = sprig.a;
    ALPHA_SCISSOR_THRESHOLD = .46;
    // Two-sided cutouts carry the crown's outward normal on both faces, independent of the view.
    NORMAL = normalize(crown_normal);
    float shelter=mix(.78,1.,smoothstep(.12,.78,1.-UV.y));
    ALBEDO = sprig.rgb * mix(vec3(.72,.82,.75),vec3(.99,.98,.85),variation) * shelter;
    ROUGHNESS = .73;
    BACKLIGHT = vec3(.18,.14,.055)*sprig.rgb;
}
