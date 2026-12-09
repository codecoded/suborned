shader_type spatial;
render_mode unshaded;
#include "res://records/records_room_light.gdshaderinc"
uniform sampler2D fittings : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying vec3 position_world;
varying vec3 normal_world;
void vertex(){
    position_world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
void fragment(){
    vec3 ink=texture(fittings,UV).rgb;
    bool screen=UV.x>.5 && UV.y>.5;
    bool vitreous=UV.x>.5 && UV.y<.5;
    ALBEDO=archive_printed_light(position_world,normalize(normal_world),normalize(CAMERA_POSITION_WORLD-position_world),
                                 ink,vitreous?.33:.60,vitreous?.14:0.);
    if(screen) ALBEDO=mix(ALBEDO,ink,.76);
}
