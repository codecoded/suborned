// Survey coordinates of the postal pavement master. Outside the court the original slabs continue.
uniform sampler2D paving_master : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paving_master_finish : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paving_light : filter_linear_mipmap, repeat_disable;
uniform bool postal_walk = false;

vec2 pavement_uv(vec3 pos) {
    return (pos.xz - vec2(-24., -28.)) / vec2(48., 24.);
}

float apron_weight(vec2 uv) {
    vec2 edge = min(uv, 1. - uv) * vec2(48., 24.);
    return smoothstep(0., 1.65, min(edge.x, edge.y));
}

float inlay_strip(float d, float width, float pixel) {
    return 1. - smoothstep(width, width+pixel, abs(d));
}

void avenue_stone(vec3 at, inout vec3 colour, inout float roughness) {
    // The dark stone tram-edge courses turn around the iron palm wells.
    float edge = min(abs(at.z - 5.87), abs(at.z - 20.83));
    // Beyond the mesh landing, the booking frontage continues to the clock pier.
    if (at.x < .004 && at.x > -8.93) {
        edge = min(edge,abs(at.z-2.18));
    }
    if (edge < .57) {
        float pixel = max(fwidth(at.z), .009);
        float belt = inlay_strip(edge, .14, pixel);
        float hairline = inlay_strip(edge - .27, .022, pixel);
        colour = mix(colour, vec3(.128, .238, .201), belt*.78);
        colour = mix(colour, vec3(.35, .29, .184), hairline*.76);
        roughness = mix(roughness, .44, max(belt,hairline));
    }
}
