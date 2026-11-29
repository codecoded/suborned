shader_type spatial;
render_mode cull_disabled, depth_draw_never;
uniform sampler2D harbour : source_color, filter_linear_mipmap;
varying vec3 pos;
varying vec3 facing;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;facing=MODEL_NORMAL_MATRIX*NORMAL;}
void fragment(){
    vec3 eye=normalize(pos-CAMERA_POSITION_WORLD);
    vec3 n=normalize(facing);
    vec3 r=reflect(eye,n);
    vec2 uv=vec2(atan(r.z,r.x)/TAU+.5,acos(clamp(r.y,-1.,1.))/PI);
    float rim=pow(1.-abs(dot(eye,n)),2.);
    ALBEDO=mix(vec3(.08,.27,.29),textureLod(harbour,uv,2.4).rgb,.17+rim*.21);
    ROUGHNESS=.17;METALLIC=.19;ALPHA=.37+rim*.20;
}
