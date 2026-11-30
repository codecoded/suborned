shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D veneer : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D pores : filter_linear_mipmap_anisotropic,repeat_disable;
void fragment(){
    vec3 surface=texture(pores,UV).rgb;
    vec2 xy=surface.rg*2.-1.;
    NORMAL_MAP=vec3(surface.rg,.5+.5*sqrt(max(0.,1.-dot(xy,xy))));
    NORMAL_MAP_DEPTH=.65;
    ALBEDO=texture(veneer,UV).rgb;
    ROUGHNESS=surface.b;
    METALLIC=0.;
    SPECULAR=.39;
}
