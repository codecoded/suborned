// Preconvolved Harbour lighting in octahedral charts, shared by paving and rolling stock.
uniform sampler2D floor_radiance : filter_linear, repeat_disable;
vec2 pack_octahedron(vec3 direction) {
    vec3 p = direction / dot(abs(direction),vec3(1.));
    if (p.z < 0.) p.xy = (1.-abs(p.yx))*mix(vec2(-1.),vec2(1.),step(vec2(0.),p.xy));
    return p.xy*.5+.5;
}

vec3 radiance_band(int probe, float band, vec2 uv) {
    // First and last texel centres of the 156x156 inner image. Two guard texels on every side.
    vec2 pixel = vec2(float(probe),band)*160. + 2.5 + uv*155.;
    vec3 code = texture(floor_radiance,pixel/vec2(2240.,800.)).rgb;
    return 4.*code*code;
}
