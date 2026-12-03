shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/street_object_light.gdshaderinc"
uniform sampler2D print_sheet:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D finish_sheet:filter_linear_mipmap_anisotropic,repeat_disable;
varying flat int stock;
varying flat float glazing;
varying float cavity;
varying float rack_light;

void vertex() {
    stock=int(UV2.x*16.);
    cavity=clamp((fract(UV2.x*16.)-.125)/.75,0.,1.);
    glazing=floor(UV2.y*16.);
    rack_light=clamp((fract(UV2.y*16.)-.125)/.75,0.,1.);
    street_metres=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    street_region=floor_region(street_metres.xz);
    street_fill=street_diffuse(street_metres,normalize(MODEL_NORMAL_MATRIX*NORMAL),street_region);
}
void fragment() {
    vec3 dye=texture(print_sheet,UV).rgb;
    vec4 finish=texture(finish_sheet,UV);
    NORMAL_MAP=vec3(finish.rg,1.);
    ROUGHNESS=mix(finish.b,.23,glazing);
    METALLIC=stock==3?.76:0.;
    AO=finish.a*mix(.23,1.,cavity);
    AO_LIGHT_AFFECT=.18;
    ALBEDO=dye;
    IRRADIANCE=street_fill;
    IRRADIANCE.rgb+=vec3(.47,.32,.18)*rack_light;
    vec3 n=normalize(NORMAL+TANGENT*(finish.r*2.-1.)+BINORMAL*(finish.g*2.-1.));
    RADIANCE=street_specular(street_metres,mat3(INV_VIEW_MATRIX)*reflect(-VIEW,n),ROUGHNESS,street_region);
    if(stock==7 && UV.y<.375) EMISSION=dye*.57;
}
