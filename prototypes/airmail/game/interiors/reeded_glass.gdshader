shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;
#include "res://interiors/interior_atlas.gdshaderinc"
varying vec3 local_pos;
varying vec3 local_normal;

void vertex(){
    local_pos=VERTEX;
    local_normal=NORMAL;
}

void fragment(){
    // The counter is a curved shell; its arc length is authored into UV.x.
    vec3 colour;
    vec3 finish;
    interior_sample(vec2(UV.x,-local_pos.y),vec2(0.),colour,finish);
    float reed=clamp(2.*finish.r-1.,-.46,.46);
    vec3 n=normalize(local_normal);
    vec3 side=normalize(cross(vec3(0.,1.,0.),n));
    vec3 face=normalize(mat3(VIEW_MATRIX)*MODEL_NORMAL_MATRIX*(n+side*reed));
    if(!FRONT_FACING)face=-face;
    NORMAL=face;
    float edge=pow(1.-clamp(dot(face,VIEW),0.,1.),3.);
    ALBEDO=mix(vec3(.72,.82,.85),colour,.16);
    ROUGHNESS=finish.b;
    SPECULAR=.62;
    ALPHA=clamp(.12+abs(reed)*.36+edge*.33,.12,.64);
}
