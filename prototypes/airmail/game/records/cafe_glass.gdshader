shader_type spatial;
render_mode blend_mix, cull_back, depth_draw_never;
uniform sampler2D streets : source_color,filter_linear_mipmap,repeat_enable;
varying vec3 pos;
varying vec3 norm;
void vertex(){
    pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    norm=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
    vec3 n=normalize(norm);
    vec3 view=normalize(pos-CAMERA_POSITION_WORLD);
    vec3 r=reflect(view,n);
    vec2 uv=vec2(atan(r.z,r.x)/TAU+.5,acos(clamp(r.y,-1.,1.))/PI);
    vec3 reflected=textureLod(streets,uv,1.9).rgb;
    float edge=pow(1.-abs(dot(n,-view)),2.);
    ALBEDO=mix(vec3(.12,.25,.25),reflected,.51);
    ALPHA=.20+.40*edge;
    METALLIC=.26; ROUGHNESS=.19;
}
