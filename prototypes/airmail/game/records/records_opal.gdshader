shader_type spatial;
render_mode unshaded;
varying vec3 room_position;

void vertex() {
    room_position=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
}

// A small white reflection on the polished outer casing moves across the milk
// glass as the camera moves. The extent is the real fixture's apparent radius.
float opal_glint(vec3 ray,vec3 to_light,float radius) {
    float t=dot(ray,to_light);
    vec3 offset=to_light-t*ray;
    float spread=radius+.018*max(t,0.);
    return smoothstep(.6,.86,t)*(1.-smoothstep(.10,1.,dot(offset,offset)/(spread*spread)));
}

float opal_window(vec3 ray,vec3 p,bool west) {
    float component=west?-ray.x:ray.z;
    float distance=west?p.x+8.50:-6.51-p.z;
    float t=distance/max(.002,component);
    vec3 hit=p+ray*t;
    vec2 frame=west?vec2(hit.z+18.65,hit.y-5.85):vec2(hit.x,hit.y-2.23);
    vec2 half_span=west?vec2(.93,4.15):vec2(2.60,1.43);
    float feather=.05+.032*max(t,0.);
    vec2 edge=1.-smoothstep(half_span-feather,half_span+feather,abs(frame));
    float mullion=smoothstep(.012,.065+feather*.15,abs(frame.x));
    return step(.002,component)*step(0.,t)*edge.x*edge.y*(.37+.63*mullion);
}

void fragment() {
    vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 eye=normalize(CAMERA_POSITION_WORLD-room_position);
    float face=clamp(dot(n,eye),0.,1.);
    float core=smoothstep(.04,.90,face)*(.89+.11*max(0.,-n.y));
    float fine=.015*cos(UV.x*TAU*26.)*(1.-smoothstep(.04,.19,fwidth(UV.x)*26.));
    vec3 light=mix(vec3(.50,.305,.156),vec3(1.44,1.08,.62),clamp(core+fine,0.,1.));
    vec3 ray=reflect(-eye,n);
    bool west=room_position.x< -3.82 || room_position.z< -15.4;
    float window=opal_window(ray,room_position,west);
    vec3 a=west?vec3(-7.57,5.65,-19.55):vec3(-2.73,4.46,-11.65);
    vec3 b=west?vec3(-4.26,5.65,-19.55):vec3(2.73,4.46,-11.65);
    float bulbs=opal_glint(ray,a-room_position,.18)+opal_glint(ray,b-room_position,.18);
    light+=window*vec3(.29,.38,.52)+bulbs*vec3(.91,.74,.54);
    ALBEDO=OUTPUT_IS_SRGB ? 1.055*pow(light,vec3(1./2.4))-.055 : light;
}
