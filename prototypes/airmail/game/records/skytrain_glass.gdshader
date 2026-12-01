shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, specular_schlick_ggx;
#include "res://records/architectural_finish.gdshaderinc"
#include "res://records/harbour_radiance_map.gdshaderinc"
varying vec3 point;
varying vec3 facing;
void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    facing=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
    vec3 n=normalize(facing),eye=normalize(CAMERA_POSITION_WORLD-point);
    float rim=pow(1.-max(dot(n,eye),0.),2.);
    vec3 ray=reflect(-eye,n);
    vec3 sky=mix(harbour_reflected_light(ray),radiance_band(9,0.,pack_octahedron(ray)),.85);
    ALBEDO=vec3(.048,.080,.12);
    METALLIC=.18; ROUGHNESS=.145;
    EMISSION=sky*(.36+.46*rim);
    ALPHA=.44+.40*rim;
}
