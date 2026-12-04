// Only the Exchange shell binds this material sample. RGB is the fired clay
// and alpha is the roughness of the glaze, both from a 65 cm square specimen.
uniform bool exchange_clad = false;
uniform sampler2D exchange_ironspot : source_color, filter_linear_mipmap_anisotropic, repeat_enable;

void exchange_surface(vec2 bay_uv, vec3 n, vec3 eye, float exposure,
        out vec3 dye, out vec3 shaped, out float rough, out float metal, out vec3 reflected) {
    // The massing exporter packs four 3.05 m bays and two 3.75 m storeys per repeat.
    // U is cumulative length around the shell, including its rounded corners.
    vec2 metres = bay_uv * vec2(12.2, 7.5);
    vec2 units = metres / vec2(1.525, .9375);
    vec2 panel = floor(units);
    vec2 local = fract(units);
    vec2 edge = min(local, 1. - local) * vec2(1.525, .9375);
    vec2 footprint = max(fwidth(metres), vec2(.0001));
    vec2 joint = (1. - smoothstep(vec2(.002), vec2(.006) + .5 * footprint, edge))
            * (1. - smoothstep(vec2(.012), vec2(.06), footprint));
    vec2 cut = fract(panel * vec2(.618, .414) + panel.yx * vec2(.271, .733));
    vec4 clay = textureGrad(exchange_ironspot, metres / .65 + cut, dFdx(metres) / .65, dFdy(metres) / .65);
    float seam = max(joint.x, joint.y);
    dye = clay.rgb * (.92 + .16 * cut.x) * (1. - .27 * seam) * mix(.79, 1., exposure);
    // Narrow moulded jambs catch grazing light. Their detail averages away
    // before the 6 cm reeds approach a screen pixel.
    float jamb = abs(fract(metres.x / 3.05 + .5) - .5) * 3.05;
    float reeds = (1. - smoothstep(.13, .18, jamb)) * (1. - smoothstep(.009, .028, footprint.x));
    float slope = .27 * sin(metres.x * TAU / .061) * reeds;
    vec2 shoulder = (1. - smoothstep(vec2(.002), vec2(.022), edge)) * sign(.5 - local)
            * (1. - smoothstep(vec2(.008), vec2(.038), footprint));
    vec3 along = normalize(vec3(n.z, 0., -n.x));
    shaped = normalize(n + along * (slope - .17 * shoulder.x) - vec3(0., .17 * shoulder.y, 0.));
    rough = mix(clay.a, .64, seam);
    metal = 0.;
    float rim = 1. - max(dot(eye, shaped), 0.);
    vec3 ray = reflect(-eye, shaped);
    vec3 daylight = mix(harbour_reflected_light(ray), harbour_panorama(ray, 3. + 4. * rough), .6);
    reflected = daylight * (.045 + .16 * rim * rim) * mix(.62, 1., exposure) * (1. - .67 * seam);
}
