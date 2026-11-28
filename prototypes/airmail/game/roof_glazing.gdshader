shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
uniform sampler2D metal_finish : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool nursery = false;
varying vec3 at;
varying vec3 outward;
void vertex() {
    at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    outward = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}
void fragment() {
    vec2 uv = UV;
    vec3 eye = PROJECTION_MATRIX[3][3]>.5 ? INV_VIEW_MATRIX[2].xyz : normalize(CAMERA_POSITION_WORLD-at);
    float glance = pow(1.-clamp(abs(dot(normalize(outward),eye)),0.,1.),2.);
    vec4 fleck = texture(metal_finish, at.xz*.71 + vec2(at.y*.34,at.y*.19));
    float lead = min(min(uv.x,1.-uv.x),min(uv.y,1.-uv.y));
    float seal = 1.-smoothstep(.008,.055,lead);
    float corrugation = sin((uv.x+at.z*.08)*47.)*.5+.5;
    float sky = .22+.52*glance+.18*fleck.b;
    vec3 deep = nursery ? vec3(.043,.108,.070) : vec3(.048,.139,.143);
    vec3 light = nursery ? vec3(.36,.44,.30) : vec3(.32,.48,.47);
    ALBEDO = mix(deep,light,sky) * (1.-.42*seal);
    ROUGHNESS = clamp(.22+.10*fleck.a + .12*seal + .035*corrugation,.18,.52);
    METALLIC = .32;
    SPECULAR = .67;
    EMISSION = mix(vec3(.052,.066,.047),vec3(.08,.055,.027),float(nursery)) * (1.-glance)*(1.-.9*seal);
}
