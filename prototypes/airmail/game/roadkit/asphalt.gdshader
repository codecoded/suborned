shader_type spatial;
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D use_map : filter_linear_mipmap, repeat_disable;
uniform bool local_wear = true;
varying vec2 metres;
void vertex(){ metres=(MODEL_MATRIX*vec4(VERTEX,1.)).xz; }
void fragment(){
    vec2 broad=metres/16., fine=mat2(vec2(.83,.56),vec2(-.56,.83))*metres/2.8;
    vec3 macro=texture(aggregate,broad).rgb;
    vec3 grain=texture(aggregate,fine).rgb;
    vec2 uv=(metres-vec2(-116.,-69.))/vec2(164.,102.);
    vec3 wear=vec3(0.);
    if(local_wear && all(greaterThan(uv,vec2(0.))) && all(lessThan(uv,vec2(1.)))){wear=texture(use_map,uv).rgb;}
    float mineral=dot(mix(macro,grain,.24),vec3(.24,.62,.14));
    // A fine, cool mineral surface with broader, warmer resurfaced strips.
    vec3 tar=mix(vec3(.070,.110,.131),vec3(.32,.345,.35),smoothstep(.15,.77,mineral));
    tar=mix(tar,tar*vec3(.88,.88,.86),wear.g);
    tar+=.026*(macro-grain);
    ALBEDO=tar*(1.-.17*wear.r-.22*wear.g-.30*wear.b);
    ROUGHNESS=.84-.36*wear.r-.30*wear.b-.09*wear.g;
    NORMAL_MAP=texture(relief,fine).rgb;
    NORMAL_MAP_DEPTH=.21-wear.r*.075;
    SPECULAR=.47;
}
