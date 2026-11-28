shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://irradiance.gdshaderinc"
#include "res://court_floor.gdshaderinc"
uniform sampler2D casting_colour : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D casting_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D casting_finish : filter_linear_mipmap_anisotropic, repeat_disable;

uniform bool stone_courses = false;

void vertex() {
    surface_world = (MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
    surface_normal = MODEL_NORMAL_MATRIX * NORMAL;
}

void fragment() {
    vec3 albedo = texture(casting_colour, UV).rgb;
    vec4 finish = texture(casting_finish, UV);
    vec3 light = vec3(1.,1.,0.);
    vec2 plan = pavement_uv(surface_world);
    float apron = apron_weight(plan);
    if (apron > 0.) { light = mix(light,texture(paving_light,plan).rgb,apron); }
    bool swallow = !stone_courses && UV.x < .5;
    if (swallow) {
        vec3 mortar = texture(paving_master,plan).rgb;
        vec4 stone = texture(paving_master_finish,plan);
        albedo = mix(mortar,albedo,finish.a*.92);
        finish.g = mix(stone.b,.40,finish.a);
        finish.b = 0.;
    }
    float shelter = (1.-light.r)*(1.-.64*light.g);
    ALBEDO = albedo * mix(vec3(1.),vec3(.69,.77,.84),shelter);
    ROUGHNESS = finish.g;
    METALLIC = finish.b;
    NORMAL_MAP = texture(casting_normal,UV).rgb;
    NORMAL_MAP_DEPTH = .80;
    vec4 field = local_irradiance(surface_world,surface_normal);
    AO = finish.r * mix(.36,1.,field.a) * mix(.51,1.,light.r);
    AO_LIGHT_AFFECT = .03;
    EMISSION = albedo * (field.rgb * vec3(1.37,1.06,.79) + light.b * vec3(.27,.165,.075)) * (1.-METALLIC)
        + ((swallow || stone_courses) ? 0. : finish.a) * vec3(.34,.54,.40);
}
