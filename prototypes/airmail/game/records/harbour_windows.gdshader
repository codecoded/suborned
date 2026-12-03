shader_type spatial;
#include "res://records/window_rooms.gdshaderinc"
uniform sampler2D reflection : source_color, filter_linear_mipmap,repeat_enable;
uniform vec3 shop_emission = vec3(0.);
uniform float shop_floor = 0.;
uniform bool crown_arcade = false;
uniform vec2 arcade_centre;
varying vec3 point;
varying vec3 side;
void vertex(){point=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;side=MODEL_NORMAL_MATRIX*NORMAL;}
void fragment(){
    vec3 n=normalize(side), eye=normalize(CAMERA_POSITION_WORLD-point);
    float height=point.y-shop_floor;
    float frontage=abs(n.x)>.71?-point.z*sign(n.x):point.x*sign(n.z);
    if (crown_arcade) {
        vec2 radial=point.xz-arcade_centre;
        frontage=-atan(radial.y,radial.x)*33.2*sign(dot(radial,n.xz));
    }
    vec2 bay=vec2(frontage/3.5,(height-.5)/3.2);
    // One continuous shop level between the Crown walk's sill and cornice.
    if (crown_arcade) bay.y=clamp(height/3.45,.001,.999);
    float glow=0.;
    float room=(1.-smoothstep(45.,95.,distance(point,CAMERA_POSITION_WORLD)))*(1.-smoothstep(.3,.82,abs(n.y)));
    vec3 interior=COLOR.rgb;
    if (room>.001) interior=window_interior(eye,n,bay,floor(bay),crown_arcade,glow);
    vec3 r=reflect(-eye,n);
    vec2 sky_uv=vec2(atan(r.z,r.x)/TAU+.5,acos(clamp(r.y,-1.,1.))/PI);
    vec3 sky=texture(reflection,sky_uv).rgb;
    float sheen=(crown_arcade?.105:.22)+.46*pow(1.-clamp(dot(n,eye),0.,1.),3.);
    vec3 pane=mix(COLOR.rgb,mix(interior,sky,sheen),room*(crown_arcade?.95:.82));
    ALBEDO=pane; EMISSION=room*(interior*.15+glow*vec3(.09,.055,.019)); ROUGHNESS=.25; METALLIC=.27;
    if (shop_emission.r>0. && height<3.60 && height>.48 && abs(n.y)<.30) {
        // Transmitted light and the opal transom are visible in both the frontage and its reflection.
        float glass_light = smoothstep(.17,.57,interior.r)*smoothstep(.025,.17,interior.r-interior.b);
        // Exposed walnut and scarlet cloth also contain red. Only bright lamp
        // glass gets the extra warm spill inside the furnished Crown shops.
        if (crown_arcade) glass_light*=.36*smoothstep(.61,.87,min(interior.g,interior.r));
        float divider = min(fract(bay.x),1.-fract(bay.x));
        float transom = (1.-smoothstep(.045,.105,abs(height-3.25)))*smoothstep(.013,.045,divider);
        EMISSION += shop_emission*(glass_light*room + vec3(1.70,1.84,2.05)*transom);
    }
}
