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
    vec3 reflected=textureLod(streets,uv,1.65).rgb;
    float edge=pow(1.-clamp(abs(dot(n,-view)),0.,1.),3.);
    ALBEDO=mix(vec3(.52,.61,.64),reflected,.70);
    ALPHA=.068+.31*edge;
    METALLIC=.07; ROUGHNESS=.20;
}
