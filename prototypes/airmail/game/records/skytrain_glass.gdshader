shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
#include "res://records/architectural_finish.gdshaderinc"
uniform sampler2D railway_sky : filter_linear_mipmap, repeat_enable;
uniform float door_travel=0.;
varying vec3 point;
varying vec3 facing;
void vertex(){
    if(railway_finish_id(COLOR.a)==7) VERTEX.z+=sign(VERTEX.z)*door_travel;
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    facing=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
    vec3 n=normalize(facing),eye=normalize(CAMERA_POSITION_WORLD-point);
    float rim=pow(1.-max(dot(n,eye),0.),2.);
    vec3 ray=reflect(-eye,n);
    vec2 uv=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-1.,1.))/PI);
    vec3 code=textureLod(railway_sky,uv,.65).rgb;
    vec3 sky=mix(harbour_reflected_light(ray),4.*code*code,.89);
    ALBEDO=vec3(.066,.057,.049);
    METALLIC=.18; ROUGHNESS=.145;
    EMISSION=sky*(.76+.55*rim);
    ALPHA=.45+.40*rim;
}
