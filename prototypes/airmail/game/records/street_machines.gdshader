shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D print_sheet:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D finish_sheet:filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D harbour_sky:filter_linear_mipmap,repeat_enable;
varying flat int stock;
varying flat float glazing;

void vertex() {
    stock=int(UV2.x*16.);
    glazing=step(.0625,UV2.y);
}
void fragment() {
    vec3 dye=texture(print_sheet,UV).rgb;
    vec4 finish=texture(finish_sheet,UV);
    NORMAL_MAP=vec3(finish.rg,1.);
    ROUGHNESS=mix(finish.b,.23,glazing);
    AO=finish.a;
    ALBEDO=dye;
    float metal=stock==3?.78:0.;
    METALLIC=metal;
    if(stock<7 || stock==8 || stock==9 || glazing>.5) {
        vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL));
        vec2 sky_uv=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-.999,.999))/PI);
        vec3 sample_sky=textureLod(harbour_sky,sky_uv,2.7).rgb;
        vec3 light=4.*sample_sky*sample_sky;
        if(OUTPUT_IS_SRGB) light=1.055*pow(max(light,vec3(.00001)),vec3(1./2.4))-.055;
        float fresnel=pow(1.-clamp(dot(normalize(NORMAL),VIEW),0.,1.),3.);
        EMISSION=light*(.038+.10*fresnel+.37*metal+glazing*(.045+.26*fresnel))*(1.-ROUGHNESS);
    } else if(stock==7 && UV.y<.375) {
        EMISSION=dye*.57;
    }
}
