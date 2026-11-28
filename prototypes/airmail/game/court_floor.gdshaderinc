// Survey coordinates of the postal pavement master. Outside the court the original slabs continue.
uniform sampler2D paving_master : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paving_master_finish : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D paving_light : filter_linear_mipmap, repeat_disable;
uniform bool postal_walk = false;

vec2 pavement_uv(vec3 pos) {
    return (pos.xz - vec2(-38., -24.5)) / vec2(64., 32.);
}

float apron_weight(vec2 uv) {
    vec2 edge = min(uv, 1. - uv) * vec2(64., 32.);
    return smoothstep(0., .65, min(edge.x, edge.y));
}

// The light survey reaches beyond the paving master to cover the west wing.
vec3 pavement_lighting(vec3 pos) {
    vec2 metres = pos.xz - vec2(-36., -28.);
    vec2 span = vec2(60., 24.);
    vec2 edge = min(metres, span - metres);
    float weight = smoothstep(0., 1.65, min(edge.x, edge.y));
    vec3 open_sky = vec3(1., 1., 0.);
    if (weight <= 0.) { return open_sky; }
    return mix(open_sky, texture(paving_light, metres / span).rgb, weight);
}

float inlay_strip(float d, float width, float pixel) {
    return 1. - smoothstep(width, width+pixel, abs(d));
}

// Two squares per paver, laid in the same interlocking bond as the offline
// quarry colours. Sub-centimetre bed and bevel detail survives at foot level.
void paver_joints(vec2 world, float grain, float coverage, inout vec3 stone, inout vec2 slope) {
    vec2 axis = world - vec2(9.35, -16.);
    vec2 grid = vec2(axis.x+axis.y, axis.y-axis.x) * (.70710678/.235);
    vec2 cell = floor(grid);
    vec2 f = fract(grid);
    float phase = mod(cell.x-cell.y,4.);
    bool across = phase < 2.;
    vec2 local = across ? vec2(f.x+phase,f.y) : vec2(f.y+(phase==2. ? 1. : 0.), f.x);
    vec2 side = min(local,vec2(2.,1.)-local)*.235;
    float d = min(side.x,side.y) + (grain-.5)*.008;
    float pixel = clamp(max(fwidth(grid.x),fwidth(grid.y))*.235*.55,.001,.055);
    float mortar = 1.-smoothstep(.006-pixel,.006+pixel,d);
    float bevel = (1.-smoothstep(.006,.020+pixel,d))*(1.-mortar);
    stone *= 1.-coverage*mortar*.49;
    vec2 along = vec2(.70710678,.70710678);
    vec2 cross_axis = vec2(-.70710678,.70710678);
    vec2 direction = side.x < side.y ? (across ? along : cross_axis)*sign(1.-local.x)
                                     : (across ? cross_axis : along)*sign(.5-local.y);
    slope -= direction * bevel * coverage * .22;
}

void avenue_stone(vec3 at, inout vec3 colour, inout float roughness) {
    // The dark stone tram-edge courses turn around the iron palm wells.
    float edge = min(abs(at.z - 5.87), abs(at.z - 20.83));
    // Beyond the mesh landing, the booking frontage continues to the clock pier.
    if (at.x < -2.4 && at.x > -8.93) {
        edge = min(edge,abs(at.z-.70));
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
