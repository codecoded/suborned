shader_type spatial;
uniform vec4 paint : source_color;
uniform sampler2D finish : repeat_enable, filter_linear_mipmap_anisotropic;
varying vec3 at;
void vertex(){
    at = VERTEX;
}
void fragment(){
    vec2 pos = at.xz;
    vec2 panel = vec2(pos.x/.64,pos.y/1.95+floor(pos.x/.64)*.5);
    vec2 d = abs(fract(panel+.5)-.5);
    vec2 aa = max(fwidth(panel),vec2(.002));
    vec2 seam = (1.-smoothstep(vec2(.014),vec2(.014)+aa,d))*(1.-smoothstep(vec2(.1),vec2(.45),aa));
    vec4 wear = texture(finish,pos*vec2(.61,.37));
    float joint = max(seam.x,.55*seam.y);
    ALBEDO = paint.rgb*(.78+.41*wear.b)*(1.-.44*joint);
    ROUGHNESS = .63+.17*wear.a-.16*joint;
    METALLIC = .23;
    NORMAL_MAP = vec3(wear.rg,1.);
    NORMAL_MAP_DEPTH = .19;
}
