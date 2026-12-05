// The ceiling and the street projection each occupy 96 rows with a 16-row gutter.
uniform sampler2D porch_irradiance : filter_linear, repeat_disable;
uniform vec3 porch_origin=vec3(0.,-1000.,0.);
uniform float lamp_power=1.;

float records_irradiance(vec3 point,vec3 normal,inout vec3 dye,inout vec3 reflected) {
    vec3 p=point-porch_origin;
    bool ceiling=normal.y<-.85 && abs(p.y-3.79)<.11;
    if(abs(p.x)>6. || (ceiling ? (p.z < -1.19 || p.z > 3.38) :
            (normal.z<.78 || p.y<0. || p.y>3.78 || p.z< -4.25 || p.z>3.55))) return 0.;
    float v=ceiling ? (p.z+1.19)/4.57 : p.y/3.78;
    vec4 light=texture(porch_irradiance,vec2(.5+p.x/12.,((ceiling ? 16.:144.)+v*96.)/256.));
    float weight=ceiling ? 1. : 1.-smoothstep(.055,.18,abs(3.55-p.z-8.*light.a));
    // Use the projected depth to keep the lighting on its physical pier or recess.
    if(ceiling) {
        // Five pressed brass trays share the ceiling chart. The shoulder catches light beside its narrow rebate.
        float relief=light.a-.5;
        float value=dot(dye,vec3(.30,.59,.11));
        dye=mix(dye,vec3(value),.51)*vec3(1.075,1.015,.96)*(1.+.82*relief);
        reflected=mix(reflected,vec3(dot(reflected,vec3(.30,.59,.11))),.34);
        reflected+=vec3(.16,.135,.096)*max(0.,relief);
    }
    vec3 pigment=dye;
    dye*=mix(vec3(1.),mix(vec3(.53,.61,.69),vec3(1.025),light.r),weight);
    float lamp=lamp_power*light.b/max(.19,1.-light.b);
    reflected+=weight*(pigment*vec3(.49,.38,.25)*light.g*light.g+
            mix(pigment,vec3(.77,.72,.63),ceiling ? .55 : .18)*vec3(.60,.49,.35)*lamp);
    return weight;
}
