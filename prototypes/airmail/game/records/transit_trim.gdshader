shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D trim_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D neighbourhood : source_color, filter_linear_mipmap, repeat_enable;
#include "res://records/architectural_finish.gdshaderinc"
#include "res://records/pier_finish.gdshaderinc"
varying vec3 place;
varying vec3 facing;
varying flat int finish;
varying float openness;

void vertex() {
    place = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
    facing = MODEL_NORMAL_MATRIX * NORMAL;
    int grade; float sky;
    construction_grade(COLOR.a,grade,sky);
    finish=grade; openness=sky;
}
void fragment() {
    if (UV.y < 0.) {
        vec3 dye,n,reflected;
        float rough,metal;
        infrastructure_surface(place,normalize(facing),normalize(CAMERA_POSITION_WORLD-place),
                harbour_pigment(COLOR.rgb),finish,openness,UV,dye,n,rough,metal,reflected);
        ALBEDO=dye; ROUGHNESS=rough; METALLIC=metal; EMISSION=reflected;
        NORMAL=normalize(mat3(VIEW_MATRIX)*n);
        AO=mix(.54,1.,openness);
    } else {
        vec4 trim = texture(trim_sheet, UV);
        vec3 n = normalize(facing);
        vec3 eye = normalize(CAMERA_POSITION_WORLD - place);
        vec3 r = reflect(-eye, n);
        vec2 panorama = vec2(atan(r.z, r.x) / TAU + .5, acos(clamp(r.y, -.9999, .9999)) / PI);
        float metal = trim.a;
        float polish = smoothstep(.87, 1., metal);
        float grazing = 1.0 - clamp(dot(n, eye), 0.0, 1.0);
        vec3 reflected = textureLod(neighbourhood, panorama, mix(3.4, 2.2, metal) - .42 * polish).rgb;
        // Gold reflects a warm window even in shade. The silver finial takes its colour from the street.
        vec3 tint = trim.rgb / max(max(trim.r, trim.g), max(trim.b, .01));
        ALBEDO = trim.rgb;
        ROUGHNESS = mix(.36, .225, metal) - .105 * polish;
        METALLIC = .78 * metal + .14 * polish;
        AO = mix(.66,1.,openness);
        EMISSION = reflected * mix(vec3(1.), tint, polish) * (.025 + .38 * metal + .35 * polish + .09 * grazing * grazing);
    }
}
