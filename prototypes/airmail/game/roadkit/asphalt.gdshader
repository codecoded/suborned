shader_type spatial;
#include "res://records/harbour_floor_light.gdshaderinc"
uniform sampler2D aggregate : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D use_map : filter_linear_mipmap, repeat_disable;
uniform bool local_wear = true;
uniform bool harbour_lighting = false;
uniform vec4 wear_bounds = vec4(-116.,-69.,164.,102.);
varying vec3 world_point;
varying vec3 world_normal;
void vertex(){
    world_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_normal=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
    vec2 metres=world_point.xz;
    vec2 broad=metres/16., fine=mat2(vec2(.83,.56),vec2(-.56,.83))*metres/2.8;
    vec3 macro=texture(aggregate,broad).rgb;
    vec3 grain=texture(aggregate,fine).rgb;
    vec2 uv=(metres-wear_bounds.xy)/wear_bounds.zw;
    vec3 wear=vec3(0.);
    if(local_wear && all(greaterThan(uv,vec2(0.))) && all(lessThan(uv,vec2(1.)))){wear=texture(use_map,uv).rgb;}
    float mineral=dot(mix(macro,grain,.24),vec3(.24,.62,.14));
    // A fine, cool mineral surface with broader, warmer resurfaced strips.
    vec3 tar=mix(vec3(.070,.110,.131),vec3(.32,.345,.35),smoothstep(.15,.77,mineral));
    tar=mix(tar,tar*vec3(.88,.88,.86),wear.g);
    tar+=.026*(macro-grain);
    ALBEDO=tar*(1.-.17*wear.r-.22*wear.g-.30*wear.b);
    ROUGHNESS=clamp(.83-.32*wear.r-.40*wear.b-.50*wear.g,.19,.87);
    vec3 bump=texture(relief,fine).rgb;
    NORMAL_MAP=bump;
    NORMAL_MAP_DEPTH=.21-wear.r*.075;
    SPECULAR=.47;
    IRRADIANCE=vec4(0.);
    RADIANCE=vec4(0.);
    if(harbour_lighting && world_normal.y>.60){
        int region=floor_region(metres);
        if(region>=0){
            IRRADIANCE=indirect_light(world_point,region);
            vec3 n=normalize(world_normal+vec3(bump.r-.5,0.,bump.g-.5)*.25);
            vec3 eye=PROJECTION_MATRIX[3][3]>.5 ? INV_VIEW_MATRIX[2].xyz : normalize(CAMERA_POSITION_WORLD-world_point);
            RADIANCE=street_radiance(local_radiance(world_point,reflect(-eye,n),ROUGHNESS,region),world_point,n,ROUGHNESS,max(wear.b,wear.g),region);
        }
    }
}
