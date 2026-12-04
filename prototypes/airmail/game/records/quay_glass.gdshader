shader_type spatial;
render_mode cull_disabled, blend_mix;

// Thin clear display glass. The skywalk reflects strongest at a grazing angle.
void fragment() {
    float edge = pow(1.0 - clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0), 4.0);
    ALBEDO = vec3(.73, .83, .86);
    ROUGHNESS = .18;
    SPECULAR = .52;
    ALPHA = .065 + .34 * edge;
}
