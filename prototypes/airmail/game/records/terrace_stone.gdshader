shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D courses : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D finish : filter_linear_mipmap_anisotropic,repeat_disable;
void fragment(){
    vec4 packed_stone=texture(finish,UV);
    vec3 stone=texture(courses,UV).rgb;
    vec2 relief=(packed_stone.rg-.5)*.54;
    NORMAL=normalize(mat3(VIEW_MATRIX)*vec3(relief.x,1.,relief.y));
    ALBEDO=stone*mix(.82,1.,packed_stone.a);
    AO=packed_stone.a;
    AO_LIGHT_AFFECT=.26;
    ROUGHNESS=packed_stone.b;
    SPECULAR=.43;
}
