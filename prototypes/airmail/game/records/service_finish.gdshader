shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/street_object_light.gdshaderinc"
uniform sampler2D paint_sheet : source_color,filter_linear_mipmap,repeat_disable;
uniform sampler2D service_response : filter_linear_mipmap,repeat_disable;

void vertex() {
    street_metres=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    street_region=floor_region(street_metres.xz);
    street_fill=street_diffuse(street_metres,normalize(MODEL_NORMAL_MATRIX*NORMAL),street_region);
}
void fragment() {
    vec3 finish=texture(service_response,UV).rgb;
    ALBEDO=texture(paint_sheet,UV).rgb;
    METALLIC=finish.r;
    ROUGHNESS=finish.g;
    SPECULAR=.38+.19*finish.b;
    IRRADIANCE=street_fill;
    RADIANCE=street_specular(street_metres,mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL)),ROUGHNESS,street_region);
}
