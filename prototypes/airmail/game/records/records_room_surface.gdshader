shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#define RECORDS_ROOM_LIGHT
#include "res://records/records_room_light.gdshaderinc"
#include "res://interiors/interior_surface.gdshaderinc"
