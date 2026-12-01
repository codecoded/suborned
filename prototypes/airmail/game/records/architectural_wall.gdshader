shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/architectural_finish.gdshaderinc"
uniform bool occupied_tower=false;
uniform sampler2D storeys : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
varying vec3 point;
varying vec3 facing;
varying flat int finish;
varying float openness;
void vertex(){
    point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    facing=MODEL_NORMAL_MATRIX*NORMAL;
    int grade; float sky;
    construction_grade(COLOR.a,grade,sky);
    finish=grade; openness=sky;
}
void fragment() {
    vec3 n=normalize(facing), eye=normalize(CAMERA_POSITION_WORLD-point);
    vec3 dye,shaped,reflected;
    float rough,metal;
    clad_surface(point,n,eye,harbour_pigment(COLOR.rgb),finish,openness,dye,shaped,rough,metal,reflected);
    if(occupied_tower) {
        vec4 bay=texture(storeys,UV);
        dye=mix(dye*bay.rgb,bay.rgb*vec3(.96,1.01,1.035),bay.a*.72);
        vec3 ray=reflect(-eye,n);
        float rim=1.-max(dot(eye,n),0.);
        reflected=mix(reflected,harbour_reflected_light(ray)*(.095+.20*rim*rim),bay.a);
        rough=mix(rough,.245,bay.a);
        metal=mix(metal,.16,bay.a);
        shaped=normalize(mix(shaped,n,bay.a));
    }
    ALBEDO=dye; ROUGHNESS=rough; METALLIC=metal; EMISSION=reflected;
    NORMAL=normalize(mat3(VIEW_MATRIX)*shaped);
    AO=mix(.54,1.,openness);
}
