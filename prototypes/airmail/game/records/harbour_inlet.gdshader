shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
varying vec2 shore;
uniform vec4 deep : source_color = vec4(.16,.39,.46,1.);
uniform vec4 shallows : source_color = vec4(.25,.52,.57,1.);
void vertex() {
    shore = (MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment() {
    // Wide wind lanes survive at skyrail distance. Filter the finer ripples
    // before they become subpixel. The sky already supplies the reflected light.
    float crest = dot(shore,vec2(.21,.63)) + 1.9*sin(shore.x*.09+shore.y*.035);
    float ripple = cos(crest+TIME*.62)*(1.-smoothstep(.5,2.7,fwidth(crest)));
    float swell = cos(shore.y*.061+shore.x*.035+2.1*sin(shore.x*.035)+TIME*.23);
    float crosswind = sin(dot(shore,vec2(-.089,.27)) + 1.7*cos(shore.y*.14)+TIME*.42);
    vec3 normal_world = normalize(vec3(.021*ripple+.014*crosswind,1.,.029*ripple+.022*swell));
    NORMAL = normalize(mat3(VIEW_MATRIX)*normal_world);
    ALBEDO = mix(deep.rgb,shallows.rgb,.35+.048*swell+.028*ripple+.019*crosswind);
    ROUGHNESS = .34;
    METALLIC = .18;
}
