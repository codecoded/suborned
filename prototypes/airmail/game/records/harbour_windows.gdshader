shader_type spatial;
#include "res://records/window_rooms.gdshaderinc"
uniform sampler2D reflection : source_color, filter_linear_mipmap,repeat_enable;
varying vec3 point;
varying vec3 side;
void vertex(){point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;side=MODEL_NORMAL_MATRIX*NORMAL;}
void fragment(){
    vec3 n=normalize(side), eye=normalize(CAMERA_POSITION_WORLD-point);
    vec2 bay=vec2((abs(n.x)>.71?point.z:point.x)/3.5,(point.y-.5)/3.2);
    float glow=0.;
    vec3 interior=room_view(eye,n,bay,floor(bay),glow);
    vec3 r=reflect(-eye,n);
    vec2 sky_uv=vec2(atan(r.z,r.x)/TAU+.5,acos(clamp(r.y,-1.,1.))/PI);
    vec3 sky=texture(reflection,sky_uv).rgb;
    float sheen=.22+.46*pow(1.-clamp(dot(n,eye),0.,1.),3.);
    float room=(1.-smoothstep(45.,95.,distance(point,CAMERA_POSITION_WORLD)))*(1.-smoothstep(.3,.82,abs(n.y)));
    vec3 pane=mix(COLOR.rgb,mix(interior,sky,sheen),room*.82);
    ALBEDO=pane; EMISSION=room*(interior*.15+glow*vec3(.09,.055,.019)); ROUGHNESS=.25; METALLIC=.27;
}
