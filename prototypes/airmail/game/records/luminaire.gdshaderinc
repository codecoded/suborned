// Clockwise, guttered quadrants: lens underside, fluted glass, bronze, nickel.
// The first channel holds optical density / stock variation, GB the surface slope.
uniform sampler2D fixture_optics : filter_linear_mipmap, repeat_disable;
uniform float lamp_power = 1.;

void fit_luminaire(vec2 uv, vec3 n, vec3 eye, sampler2D panorama, bool srgb,
        out vec3 colour, out vec3 radiance, out float rough, out float metal) {
    vec3 print = texture(fixture_optics,uv).rgb;
    bool glass = uv.y < .5;
    bool right = uv.x > .5;
    vec2 st = clamp((fract(uv*2.)-.018)/.964,vec2(0.),vec2(1.));
    vec2 slope = print.gb*2.-1.;
    bool radial = glass && !right;
    vec3 tangent = (radial || abs(n.y)>.995) ? vec3(1.,0.,0.) : normalize(vec3(-n.z,0.,n.x));
    vec3 across = radial ? vec3(0.,0.,1.) : vec3(0.,-1.,0.);
    vec3 relief = tangent*slope.x + across*slope.y;
    vec3 normal = normalize(n+(relief-n*dot(n,relief))*(glass?.53:.13));
    vec3 ray=reflect(-eye,normal);
    vec2 pano=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-.999,.999))/PI);
    vec3 captured=textureLod(panorama,pano,glass?1.4:2.2).rgb;
    vec3 reflected=4.*captured*captured;
    if(srgb) reflected=1.055*pow(max(reflected,vec3(.00001)),vec3(1./2.4))-.055;
    float facing=clamp(dot(eye,normal),0.,1.);
    if(glass) {
        float radius=length(st-.5)*2.;
        float core=radial ? 1.-smoothstep(.04,.92,radius)
                          : smoothstep(0.,.20,st.y)*(1.-.57*smoothstep(.77,1.,st.y));
        float transmission=clamp(.11+.42*print.r+.31*core+.12*facing,0.,1.);
        colour=mix(vec3(.41,.345,.257),vec3(.87,.835,.735),.22+.68*transmission);
        radiance=mix(vec3(.19,.140,.088),vec3(1.22,1.09,.86),transmission)*(.76+.24*core);
        if(radial) radiance+=vec3(.24,.217,.173)*(1.-smoothstep(.085,.31,radius));
        colour*=mix(.39,1.,lamp_power);
        radiance*=lamp_power;
        // Reflections move along the pressed ribs while the light inside stays still.
        float ridge=pow(max(dot(ray,vec3(-.51,.64,.572)),0.),19.);
        radiance+=reflected*(.055+.115*(1.-facing))+vec3(.46,.43,.36)*ridge;
        rough=.22+.13*(1.-print.r);
        metal=.025;
    } else {
        bool joint=right && st.y>.81;
        colour=joint ? vec3(.044,.036,.029) :
            (right ? vec3(.47,.314,.166) : vec3(.48,.47,.423))*(.89+.15*print.r);
        float band=exp(-abs(ray.y-.14)*9.);
        radiance=(reflected*(.31+.26*pow(1.-facing,3.))+vec3(.30)*band)
                *(right?vec3(1.,.77,.48):vec3(.91,.95,1.))*(joint?.09:1.);
        rough=joint?.57:mix(.26,.38,print.r);
        metal=joint?.13:.68;
    }
}
