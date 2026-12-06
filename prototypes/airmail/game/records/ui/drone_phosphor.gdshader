shader_type canvas_item;
render_mode unshaded;

void fragment() {
    vec3 source = texture(TEXTURE, UV).rgb;
    float light = dot(source, vec3(0.25, 0.65, 0.10));
    float tone = smoothstep(0.025, 0.96, light);
    vec3 phosphor = mix(vec3(0.07, 0.065, 0.049), vec3(0.84, 0.72, 0.47), tone);
    phosphor += vec3(0.16, 0.23, 0.31) * smoothstep(0.61, 1.0, light);
    vec2 edge = (UV - 0.5) * 2.0;
    float falloff = 1.0 - 0.12 * dot(edge * edge, edge * edge);
    // Scan lines sit on display pixels and never crawl as the aircraft turns.
    float scan = 1.0 - 0.032 * (1.0 + cos(FRAGCOORD.y * 2.0943951));
    COLOR = vec4(phosphor * falloff * scan, 1.0);
}
