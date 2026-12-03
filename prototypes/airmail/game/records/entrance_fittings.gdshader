shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

#include "res://records/luminaire.gdshaderinc"
uniform sampler2D print_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D surface_sheet : filter_linear_mipmap, repeat_disable;
uniform sampler2D street_sky : filter_linear_mipmap, repeat_enable;
uniform bool reading_open = false;
varying flat int stock;

void vertex() {
    stock=int(UV2.x*16.);
    // The two enamel admission strips are neighbouring equal-height cuts of the sheet.
    if(stock==4 && reading_open) UV.y += 52./512.;
}
void fragment() {
    if(stock==3) {
        // Original fitted UVs on the wall lanterns and caged bulkheads.
        vec2 st=clamp((UV*vec2(1024.,512.)-vec2(885.5,389.5))/vec2(133.,117.),vec2(0.),vec2(1.));
        vec2 optic=(vec2(1.,0.)+.018+.964*st)*.5;
        fit_luminaire(optic,normalize(mat3(INV_VIEW_MATRIX)*NORMAL),normalize(mat3(INV_VIEW_MATRIX)*VIEW),
                street_sky,OUTPUT_IS_SRGB,ALBEDO,EMISSION,ROUGHNESS,METALLIC);
    } else {
        vec3 dye=texture(print_sheet,UV).rgb;
        vec3 surface=texture(surface_sheet,UV).rgb;
        ALBEDO=dye;
        ROUGHNESS=surface.b;
        vec2 slope=(surface.rg*2.-1.)*.29;
        vec3 n=normalize(NORMAL+TANGENT*slope.x+BINORMAL*slope.y);
        NORMAL=n;
        if(stock==1) {
            vec3 ray=mat3(INV_VIEW_MATRIX)*reflect(-normalize(VIEW),n);
            float facing=clamp(dot(normalize(VIEW),n),0.,1.);
            vec2 panorama=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-1.,1.))/PI);
            vec3 code=textureLod(street_sky,panorama,.9+surface.b*3.).rgb;
            vec3 street=4.*code*code;
            if(OUTPUT_IS_SRGB) street=1.055*pow(max(street,vec3(.00001)),vec3(1./2.4))-.055;
            float polished=1.-smoothstep(.27,.56,surface.b);
            METALLIC=.70;
            EMISSION=street*mix(vec3(1.),dye,.32)*(.145+.38*polished+.14*(1.-facing));
        } else {
            METALLIC=stock==2 ? 0. : .13;
        }
    }
}
