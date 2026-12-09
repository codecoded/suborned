// Civic Records keeps its physical lights when the squad camera removes a wall.
// Left two quarters hold energy and direction for the opal fixtures and daylight.
// The right two quarters hold sharp/satin radiance for the reading room and stair.
uniform sampler2D archive_light : filter_linear, repeat_disable;

vec3 archive_to_linear(vec3 c) {
    if (!OUTPUT_IS_SRGB) return c;
    return mix(c / 12.92, pow((max(c,vec3(0.)) + .055) / 1.055, vec3(2.4)), step(vec3(.04045), c));
}

vec3 archive_to_output(vec3 c) {
    if (!OUTPUT_IS_SRGB) return c;
    c = max(c,vec3(0.));
    return mix(12.92*c, 1.055*pow(c,vec3(1./2.4))-.055, step(vec3(.0031308), c));
}

vec2 archive_volume_uv(vec2 xz, float level) {
    vec2 cell = vec2(mod(level,4.)*32., floor(level*.25)*64.);
    return (cell + vec2(1.5) + xz*vec2(29.,61.)) / vec2(512.,256.);
}

float archive_irradiance(vec4 field, vec3 normal) {
    // The baked first moment carries its original strength across adjacent voxels.
    float scale = 1.4 / max(1.-field.r,.012);
    vec3 moment = (field.gba-.5)*2.;
    return max(.115*field.r, .25*field.r + .755*dot(normal,moment))*scale;
}

float archive_near_box(vec2 p, vec2 centre, vec2 extent, float distance) {
    vec2 outside = max(abs(p-centre)-extent,vec2(0.));
    return 1.-smoothstep(0.,distance,length(outside));
}

float archive_contact(vec3 p, vec3 n) {
    // Wall/soffit interreflection darkens toward the *adjoining* surface.
    // Ignore the face's own plane so the centre keeps its full room colour.
    bool west=p.x< -3.82 && p.z>=-19.79;
    bool index=!west && p.y>5.06 && p.z>=-15.43;
    float side=west?abs(p.x+8.24):abs(p.x-3.39);
    float rear=west?abs(p.z+19.77):abs(p.z+(index?15.23:14.75));
    float wall=max((1.-abs(n.x))*(1.-smoothstep(0.,.38,side)),
                   (1.-abs(n.z))*(1.-smoothstep(0.,.35,rear)));
    float sill=west ? .75 : (index?5.09:.75);
    float return_edge=(1.-abs(n.y))*(1.-smoothstep(.0,.40,abs(p.y-sill)));
    float contact = max(.21*wall,.34*return_edge);
    // Each piece of stationary joinery shades the floor it actually occupies.
    if(n.y>.65 && abs(p.y-.75)<.085){
        float desk = archive_near_box(p.xz,vec2(-1.40,-12.15),vec2(.66,.44),.52);
        float bench = archive_near_box(p.xz,vec2(-2.12,-8.34),vec2(.28,.82),.27);
        float counter = archive_near_box(p.xz,vec2(2.11,-9.99),vec2(.96,.41),.39);
        float cases = archive_near_box(p.xz,vec2(0.,-14.67),vec2(3.34,.24),.32);
        contact=max(contact,max(.43*desk,.51*max(max(bench,counter),cases)));
    } else if(n.y>.65 && abs(p.y-5.09)<.085){
        contact=max(contact,.55*archive_near_box(p.xz,vec2(1.59,-14.32),vec2(1.80,.26),.38));
    }
    return 1.-contact;
}

float archive_opening(float v,float low,float high,float penumbra){
    return smoothstep(low-penumbra,low+penumbra,v) * (1.-smoothstep(high-penumbra,high+penumbra,v));
}

float archive_sun(vec3 p){
    // Trace toward the Harbour sun (58 degrees up, -17 degrees heading). The
    // glazed leaves, actual west lightwell and staff door have different heights.
    vec3 ray=vec3(-.15494,.84805,.50684);
    float front_t=(-6.51-p.z)/ray.z;
    vec3 front=p+ray*max(0.,front_t);
    float feather=.035+.016*max(0.,front_t);
    float leaves=archive_opening(front.x,-2.64,2.64,feather)*archive_opening(front.y,.80,4.38,feather);
    if(p.z < -9.58){
        vec3 wicket=p+ray*((-9.58-p.z)/ray.z);
        leaves*=archive_opening(wicket.x,-2.22,2.22,.11)*archive_opening(wicket.y,.75,3.62,.11);
    }
    float arch_t=max(0.,(-4.04-p.z)/ray.z);
    vec3 arch=p+ray*arch_t;
    float head=8.65+sqrt(max(0.,3.74*3.74-arch.x*arch.x));
    float fan=archive_opening(arch.x,-3.74,3.74,.13)*archive_opening(arch.y,5.05,head,.14);
    fan*=smoothstep(4.02,4.78,p.y);
    float west_t=max(0.,(-8.50-p.x)/ray.x);
    vec3 west=p+ray*west_t;
    float fw=.045+.014*west_t;
    float window=archive_opening(west.z,-19.58,-17.72,fw)*archive_opening(west.y,1.70,10.,fw);
    float staff=archive_opening(west.z,-23.75,-22.45,fw)*archive_opening(west.y,10.42,11.63,fw);
    float exterior=smoothstep(-6.63,-6.32,p.z);
    return clamp(max(max(leaves,fan),max(window,staff))+exterior,0.,1.);
}

vec3 archive_probe_for(vec3 p,vec3 r,float rough,bool stair) {
    vec3 low=stair?vec3(-8.29,.75,-19.76):vec3(-3.44,.75,-14.76);
    vec3 high=stair?vec3(-4.06,11.83,-12.22):vec3(3.44,4.88,-6.51);
    vec3 centre=stair?vec3(-6.18,5.20,-16.13):vec3(0.,2.22,-11.20);
    // The rear-facing cabinets upstairs take light from their gallery void.
    if (!stair && p.y>4.89) p.y-=4.34;
    p=clamp(p,low+.05,high-.05);
    vec3 walls=mix(low,high,step(vec3(0.),r));
    vec3 travel=abs(walls-p)/max(abs(r),vec3(.0001));
    r=normalize(p+r*min(travel.x,min(travel.y,travel.z))-centre);
    vec2 uv=vec2(atan(r.x,r.z)/TAU+.5,acos(clamp(r.y,-1.,1.))/PI);
    uv=(vec2(.5)+127.*uv)/vec2(512.,256.)+vec2(stair?.75:.50,0.);
    vec3 sharp=texture(archive_light,uv).rgb;
    vec3 satin=texture(archive_light,uv+vec2(0.,.50)).rgb;
    float blur=smoothstep(.15,.55,rough);
    return 7.*mix(sharp*sharp,satin*satin,blur);
}

vec3 archive_probe(vec3 p,vec3 r,float rough) {
    // The public and west probes overlap across the real doorway.
    float west=1.-smoothstep(-4.20,-3.35,p.x)*smoothstep(-15.85,-15.12,p.z);
    if(west<=0.) return archive_probe_for(p,r,rough,false);
    if(west>=1.) return archive_probe_for(p,r,rough,true);
    return mix(archive_probe_for(p,r,rough,false),archive_probe_for(p,r,rough,true),west);
}

vec3 archive_room_linear(vec3 p,vec3 n,vec3 eye,vec3 pigment,float rough,float metal) {
    vec2 xz=clamp((p.xz-vec2(-8.55,-24.60))/vec2(17.10,21.20),vec2(0.),vec2(1.));
    float y=clamp(p.y,0.,15.);
    vec2 lo=archive_volume_uv(xz,floor(y));
    vec2 hi=archive_volume_uv(xz,min(15.,floor(y)+1.));
    float warm=archive_irradiance(mix(texture(archive_light,lo),texture(archive_light,hi),fract(y)),n);
    lo.x+=.25;
    hi.x+=.25;
    float sky=archive_irradiance(mix(texture(archive_light,lo),texture(archive_light,hi),fract(y)),n);
    // Broad, nearly neutral interreflection keeps the public offices legible.
    // The opal and sky components retain their own colour and incidence.
    vec3 indirect=vec3(.205,.210,.221)*(.87+.13*n.y)
        + warm*vec3(.65,.515,.415) + sky*vec3(.71,.86,1.03);
    float ao=archive_contact(p,n);
    float facing=clamp(dot(n,eye),0.,1.);
    vec3 f0=mix(vec3(.043),min(pigment,vec3(.96)),metal);
    vec3 fresnel=f0+(max(vec3(1.-rough*.64),f0)-f0)*pow(1.-facing,5.);
    vec3 radiance=archive_probe(p,reflect(-eye,n),rough);
    return pigment*indirect*ao*(1.-metal*.91) + radiance*fresnel*(1.-.48*rough)*mix(.82,1.,ao);
}

// Isolated printed enamel, labels and chart markings use the same exposure.
// Input and return use the renderer's colour space, just like source_color.
vec3 archive_printed_light(vec3 p,vec3 n,vec3 eye,vec3 base,float rough,float metallic) {
    vec3 pigment=archive_to_linear(base);
    vec3 lit=archive_room_linear(p,n,eye,pigment,rough,metallic);
    float sun=archive_sun(p)*max(0.,dot(n,vec3(-.15494,.84805,.50684)));
    return archive_to_output(lit+pigment*sun*vec3(.98,.78,.61)*(1.-metallic));
}
