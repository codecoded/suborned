shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D print_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D finish_sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D neighbourhood : filter_linear_mipmap, repeat_enable;
varying flat int finish;

void vertex() {
    finish = int(UV2.x * 16.0);
}

void fragment() {
    vec2 uv = UV;
    vec2 dx = dFdx(UV), dy = dFdy(UV);
    if (finish <= 8) {
        vec2 tile = vec2(float(finish % 4), float(finish / 4)) * 256.0;
        vec2 span = finish == 8 ? vec2(245.,101.) : vec2(245.);
        vec2 inside = fract(UV);
        if (finish == 8) inside.y = clamp(UV.y, 0., 1.);
        uv = (tile + vec2(5.5) + inside * span) / 1024.;
        dx *= span/1024.; dy *= span/1024.;
    }
    vec3 dye = textureGrad(print_sheet, uv, dx, dy).rgb;
    vec3 surface = textureGrad(finish_sheet, uv, dx, dy).rgb;
    ALBEDO = dye;
    NORMAL_MAP = vec3(surface.rg,1.);
    NORMAL_MAP_DEPTH = .48;
    ROUGHNESS = surface.b;
    bool alloy = finish == 2 || finish == 3;
    METALLIC = alloy ? .67 : .04;
    if (alloy || finish <= 1 || finish == 6) {
        vec3 ray = mat3(INV_VIEW_MATRIX) * reflect(-VIEW, normalize(NORMAL));
        vec2 env = vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-.999,.999))/PI);
        vec3 sky = textureLod(neighbourhood,env,alloy ? 2.6 : 3.5).rgb;
        vec3 light = 4.*sky*sky;
        if (OUTPUT_IS_SRGB) light = 1.055*pow(max(light,vec3(.00001)),vec3(1./2.4))-.055;
        float grazing = pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.);
        float strength = alloy ? .21 : (finish == 6 ? .18 : .033);
        EMISSION = light * (strength+.12*grazing) * (alloy ? mix(dye,vec3(1.),.3) : vec3(1.));
    } else if (finish == 8) {
        float lens = smoothstep(.42,.70,dye.g);
        EMISSION = dye * lens * vec3(.95,.74,.48);
    } else if (finish == 9 || finish == 10 || finish == 11 || finish == 14) {
        EMISSION = dye * vec3(.43,.34,.21) * smoothstep(.15,.80,dye.g);
    } else if (finish == 12 || finish == 13) {
        EMISSION = dye * .12;
    }
}
