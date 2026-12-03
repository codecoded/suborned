shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/architectural_finish.gdshaderinc"
#include "res://records/pier_finish.gdshaderinc"
#include "res://records/wall_scuffs.gdshaderinc"
#include "res://records/records_porch_light.gdshaderinc"
// Fittings assembled in Godot use one stock material per finish.
uniform int fitting_finish = -1;
uniform vec4 fitting_pigment : source_color = vec4(1.);
uniform bool occupied_tower=false;
uniform vec4 porch_lamp=vec4(0.); // static luminous centre and scale, on its receiving wall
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
    finish=fitting_finish>=0 ? fitting_finish : grade;
    openness=fitting_finish>=0 ? 1. : sky;
}
void fragment() {
    vec3 n=normalize(facing), eye=normalize(CAMERA_POSITION_WORLD-point);
    vec3 dye,shaped,reflected;
    float rough,metal;
    vec3 pigment=fitting_finish>=0 ? fitting_pigment.rgb : harbour_pigment(COLOR.rgb);
    // The walls carrying the civic plaques have a dressed dado up to the porch soffit.
    int facing_kind=finish;
    if(porch_origin.y> -999. && finish==6 && abs(n.y)<.50 && point.y<porch_origin.y+3.79) {
        facing_kind=1;
    }
    infrastructure_surface(point,n,eye,pigment,facing_kind,openness,UV,dye,shaped,rough,metal,reflected);
    if(scuff_centre.w>0.) wall_contact(point,n,finish==1 || finish==2 || finish==6,dye,rough);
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
    float mapped=0.;
    if(porch_origin.y> -999.) mapped=records_irradiance(point,n,dye,reflected);
    if(porch_lamp.w>0. && mapped<1.) {
        vec3 to_lamp=porch_lamp.xyz-point;
        float d2=dot(to_lamp,to_lamp);
        if(d2<1.44) {
            float incidence=max(0.,dot(n,to_lamp))*inversesqrt(max(d2,.012));
            float fill=.108*porch_lamp.w*incidence*(1.-smoothstep(.56,1.44,d2))/(d2+.23);
            reflected+=dye*vec3(1.,.65,.33)*fill*(1.-mapped);
        }
    }
    ALBEDO=dye; ROUGHNESS=rough; METALLIC=metal; EMISSION=reflected;
    NORMAL=normalize(mat3(VIEW_MATRIX)*shaped);
    AO=mix(.54,1.,openness);
}
