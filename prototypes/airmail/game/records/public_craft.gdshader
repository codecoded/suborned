shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D pigment : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D response : filter_linear_mipmap_anisotropic, repeat_disable;
varying flat float underside;

void vertex() {
    underside=float(int(UV2.x*16.)==2);
}

void fragment() {
    vec4 coat=texture(response,UV);
    ALBEDO=texture(pigment,UV).rgb*(1.-.15*underside);
    NORMAL_MAP=vec3(coat.rg,1.);
    ROUGHNESS=coat.b;
    METALLIC=coat.a;
}
