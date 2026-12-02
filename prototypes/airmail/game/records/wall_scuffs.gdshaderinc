// One contact on the walking side of a particular wall. All dimensions are metres.
uniform sampler2D scuff_sheet : hint_default_black, filter_linear_mipmap, repeat_disable;
uniform vec4 scuff_centre = vec4(0.); // world position, then maximum pigment loss
uniform vec4 scuff_face = vec4(0.);   // outward XZ, inverse width, atlas cell

void wall_contact(vec3 point, vec3 normal, bool receives, inout vec3 dye, inout float roughness) {
    vec3 delta = point - scuff_centre.xyz;
    vec2 along = vec2(scuff_face.y, -scuff_face.x);
    vec2 uv = vec2(dot(delta.xz, along), -2. * delta.y) * scuff_face.z + .5;
    // Take derivatives before testing fragment coverage so the scuff filters on its edges.
    vec2 dx = dFdx(uv), dy = dFdy(uv);
    float footprint = max(length(dx), length(dy));
    if (!receives || max(abs(uv.x-.5), abs(uv.y-.5)) >= .5 || footprint >= .16) return;
    float depth = abs(dot(delta.xz, scuff_face.xy));
    float facing = dot(normal.xz, scuff_face.xy);
    if (depth >= .075 || facing <= .57) return;
    int slot = int(scuff_face.w);
    vec2 cell = vec2(float(slot % 2), float(slot / 2));
    float ink = textureGrad(scuff_sheet, (cell + uv) * .5, dx*.5, dy*.5).r;
    ink *= scuff_centre.w * smoothstep(.57,.85,facing) * (1.-smoothstep(.025,.075,depth));
    ink *= 1. - smoothstep(.065,.16,footprint);
    dye *= vec3(1.) - ink * vec3(1.,.97,.92);
    roughness = mix(roughness, .82, ink);
}
