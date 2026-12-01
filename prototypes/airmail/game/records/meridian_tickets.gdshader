shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D print_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D finish_sheet : filter_linear_mipmap_anisotropic, repeat_disable;
varying flat int finish;
varying flat float metal;
varying float bounce;
void vertex() {
    finish = int(UV2.x * 16.0);
    metal = UV2.y;
    bounce = clamp((fract(UV2.x*16.)-.125)/.75,0.,1.);
}
void fragment() {
    vec3 ink = texture(print_sheet,UV).rgb;
    vec4 surface = texture(finish_sheet,UV);
    ALBEDO = ink;
    NORMAL_MAP = vec3(surface.rg,1.);
    ROUGHNESS = surface.b;
    AO = surface.a;
    METALLIC = metal;
    EMISSION = ink*bounce*vec3(.27,.17,.09);
    if (finish == 1) EMISSION = ink * 1.7; // Opal lenses in the soffit and desk lamps.
    if (finish == 3) EMISSION = ink * .09;
}
