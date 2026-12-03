shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/street_object_light.gdshaderinc"

uniform sampler2D stock:source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D finish:filter_linear_mipmap_anisotropic,repeat_disable;
varying flat int surface_kind;
varying flat float workshop_lit;
varying float cavity;
varying vec3 works_metres;

void vertex() {
    surface_kind=int(UV2.x*16.);
    works_metres=VERTEX;
    workshop_lit=floor(UV2.y*16.);
    cavity=clamp((fract(UV2.x*16.)-.125)/.75,0.,1.);
    street_metres=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    street_region=floor_region(street_metres.xz);
    street_fill=street_diffuse(street_metres,normalize(MODEL_NORMAL_MATRIX*NORMAL),street_region);
}

float porcelain_lamp(vec3 p, vec3 source) {
    vec3 d=p-source;
    return max(0.,1.-dot(d,d)*.34)*clamp(.32-d.y,0.,1.);
}

void fragment() {
    vec3 colour=texture(stock,UV).rgb;
    vec4 coat=texture(finish,UV);
    ALBEDO=colour;
    ROUGHNESS=coat.b;
    METALLIC=surface_kind==3?.67:0.;
    NORMAL_MAP=vec3(coat.rg,1.);
    AO=coat.a*mix(.32,1.,cavity);
    AO_LIGHT_AFFECT=.16;
    IRRADIANCE=street_fill;
    // The sunlit carriageway faces this sheltered wall. Ground-facing surfaces receive less reflected daylight.
    float outside=mix(.28,1.,smoothstep(-.5,.7,(mat3(INV_VIEW_MATRIX)*NORMAL).y));
    IRRADIANCE.rgb+=vec3(.18,.14,.092)*outside*cavity;
    if (surface_kind==1 || surface_kind==0) ALBEDO*=mix(.62,1.,coat.a);
    // A fixed pair of opals illuminates the nearby roller and jambs without a shadow-map pass.
    float spill=porcelain_lamp(works_metres,vec3(2.12,3.49,.63))+
                porcelain_lamp(works_metres,vec3(6.20,2.85,.68));
    IRRADIANCE.rgb+=spill*vec3(.66,.38,.12);
    if(surface_kind==3 || surface_kind==4 || surface_kind==9) {
        RADIANCE=street_specular(street_metres,mat3(INV_VIEW_MATRIX)*reflect(-VIEW,NORMAL),ROUGHNESS,street_region);
    }
    if(surface_kind==4 && workshop_lit>.5) {
        float bench_light=1.-smoothstep(.045,.16,abs(works_metres.y-7.01));
        vec3 room=vec3(.54,.42,.29)*(.075+colour.g*.91+bench_light*.13);
        ALBEDO=mix(colour,vec3(.22,.186,.14),.26);
        EMISSION=room;
    }
    if(surface_kind==5) EMISSION=colour*(.59+.22*max(NORMAL.y,0.));
}
