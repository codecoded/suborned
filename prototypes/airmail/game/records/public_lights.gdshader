shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/luminaire.gdshaderinc"
uniform sampler2D harbour : filter_linear_mipmap, repeat_enable;
uniform vec4 sign_colour : source_color;
uniform float sign_energy;

void fragment(){
    if(UV.x>.002) {
        fit_luminaire(UV,normalize(mat3(INV_VIEW_MATRIX)*NORMAL),normalize(mat3(INV_VIEW_MATRIX)*VIEW),
            harbour,OUTPUT_IS_SRGB,ALBEDO,EMISSION,ROUGHNESS,METALLIC);
    } else {
        ALBEDO=sign_colour.rgb;
        ALBEDO*=mix(.44,1.,lamp_power);
        EMISSION=sign_colour.rgb*sign_energy*lamp_power;
    }
}
