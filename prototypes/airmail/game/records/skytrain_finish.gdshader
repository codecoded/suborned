shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/architectural_finish.gdshaderinc"
#include "res://records/harbour_radiance_map.gdshaderinc"
uniform sampler2D railway_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform vec4 route_colour : source_color = vec4(.69,.24,.19,1.);
varying flat int finish;
varying vec3 object_metres;
varying vec3 world_point;
varying vec3 world_normal;

void vertex(){
    finish=int(round(COLOR.a*8.));
    object_metres=VERTEX;
    world_point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    world_normal=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment(){
    vec3 n=normalize(world_normal);
    vec3 eye=normalize(CAMERA_POSITION_WORLD-world_point);
    float rim=1.-max(dot(eye,n),0.);
    vec3 ray=reflect(-eye,n);
    vec3 sky=harbour_reflected_light(ray);
    vec3 pigment=finish==7?route_colour.rgb:harbour_pigment(COLOR.rgb);
    if(finish==5){
        pigment=texture(railway_print,vec2(UV.x*.75,(1.-UV.y)*94./1024.+1./1024.)).rgb;
    }
    bool alloy=finish==2;
    bool painted=finish==1 || finish==5 || finish==7;
    float rough=alloy?.265:painted?.29:.66;
    if(painted || alloy){
        // Coordinates stay on the coach around curves. Worn brushed sills and
        // kiln-fired skins reuse the city's prefiltered finish data.
        vec4 grain=physical_finish(alloy?4:3,vec2(object_metres.z+.42*object_metres.x,object_metres.y+.16*object_metres.x));
        pigment*=.91+.18*grain.b;
        vec3 skyline=radiance_band(9,alloy?1.:2.,pack_octahedron(ray));
        sky=mix(sky,skyline,.77);
        rough=clamp(rough+(grain.a-.5)*.18,.18,.76);
    }
    ALBEDO=pigment; ROUGHNESS=rough; METALLIC=alloy?.77:painted?.16:.015;
    EMISSION=finish==4?pigment*.58:sky*(alloy?.42+rim*.25:painted?.060+.15*rim*rim:0.);
}
