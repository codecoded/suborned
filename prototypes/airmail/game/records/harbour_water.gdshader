shader_type spatial;
#include "res://records/harbour_floor_light.gdshaderinc"
uniform bool freeze_waves = false;
varying vec3 position_world;
void vertex() {
    position_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}
void fragment() {
    vec2 p=position_world.xz;
    float seconds=freeze_waves ? 0. : TIME;
    vec2 wave=vec2(dot(p,vec2(3.4,1.14))+seconds*1.12,dot(p,vec2(-1.63,4.11))-seconds*.84);
    vec2 swell=sin(wave+vec2(.86*sin(p.y*1.9),.95*sin(p.x*1.25)));
    vec3 n=normalize(vec3(.082*swell.x+.052*swell.y,1.,.095*swell.y-.045*swell.x));
    vec3 eye=PROJECTION_MATRIX[3][3]>.5 ? INV_VIEW_MATRIX[2].xyz : normalize(CAMERA_POSITION_WORLD-position_world);
    float caustic=pow(max(0.,1.-abs(swell.x*.57+swell.y*.43)),8.);
    float detail=1.-smoothstep(.14,.75,max(fwidth(wave.x),fwidth(wave.y)));
    ALBEDO=mix(vec3(.11,.39,.39),vec3(.37,.65,.56),caustic*detail*.73);
    NORMAL=normalize(mat3(VIEW_MATRIX)*n);
    ROUGHNESS=.13;
    METALLIC=0.;
    SPECULAR=.64;
    int region=floor_region(p);
    IRRADIANCE=vec4(0.);
    RADIANCE=vec4(0.);
    if(region>=0){
        IRRADIANCE=indirect_light(position_world,region);
        vec4 incident=street_radiance(local_radiance(position_world,reflect(-eye,n),.13,region),position_world,n,.13,.93,region);
        RADIANCE=vec4(incident.rgb*1.55,incident.a);
    }
}
