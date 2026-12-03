// Use the same baked light field as the stone under a ground-level prop.
// Interpolate the low-frequency diffuse sample. Only the specular direction changes per pixel.
#include "res://records/harbour_floor_light.gdshaderinc"
varying vec3 street_metres;
varying flat int street_region;
varying vec4 street_fill;

vec4 street_diffuse(vec3 p,vec3 n,int region) {
    if(region<0) return vec4(0.);
    vec4 fill=indirect_light(vec3(p.x,0.,p.z),region);
    fill.rgb*=mix(vec3(.48,.41,.34),vec3(1.),.5+.5*n.y);
    // The chart was surveyed on horizontal paving. Upright panels see more
    // open sky and the opposite façades through the street opening.
    fill.a*=mix(.62,.94,max(n.y,0.));
    return fill;
}
vec4 street_specular(vec3 p,vec3 ray,float roughness,int region) {
    if(region<0) return vec4(0.);
    return local_radiance(p,ray,roughness,region);
}
