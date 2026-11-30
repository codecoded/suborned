shader_type spatial;
uniform sampler2D courses : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D finish : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D paving : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec3 metres;
varying float top;
void vertex(){ metres=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz; top=(MODEL_NORMAL_MATRIX*NORMAL).y; }
void fragment(){
    vec2 uv=(metres.xz+vec2(104.,61.))/vec2(136.,85.);
    vec3 stone=texture(paving,metres.xz/7.6).rgb;
    float polish=.67;
    float occlusion=1.;
    if(all(greaterThanEqual(uv,vec2(0.))) && all(lessThanEqual(uv,vec2(1.)))){
        vec4 surface=texture(finish,uv);
        stone=texture(courses,uv).rgb;
        polish=surface.b;
        occlusion=surface.a;
        if(top>.96) NORMAL=normalize(mat3(VIEW_MATRIX)*vec3((surface.r-.5)*.47,1.,(surface.g-.5)*.47));
    }
    ALBEDO=mix(vec3(.59,.54,.42),stone,smoothstep(.5,.94,top));
    AO=occlusion; ROUGHNESS=polish; SPECULAR=.43;
}
