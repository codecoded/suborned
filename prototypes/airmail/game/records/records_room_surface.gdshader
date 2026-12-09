shader_type spatial;
// The real sun still casts shadows inside the projected door/window openings.
render_mode ambient_light_disabled, diffuse_lambert, specular_disabled;
#define RECORDS_ROOM_LIGHT
#include "res://records/records_room_light.gdshaderinc"
#include "res://interiors/interior_surface.gdshaderinc"
