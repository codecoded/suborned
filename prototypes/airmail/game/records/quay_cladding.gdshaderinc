// The packed Blender specimen covers 65 cm. Its alpha is linear glaze roughness.
uniform sampler2D exchange_ironspot : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D exchange_stock : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D court_light : filter_linear_mipmap, repeat_enable;

vec3 exchange_sky(vec3 direction, float mip) {
    vec2 at=vec2(atan(direction.z,direction.x)/TAU+.5,acos(clamp(direction.y,-.9999,.9999))/PI);
    vec3 code=textureLod(court_light,at,mip).rgb;
    vec3 light=4.*code*code;
    if(OUTPUT_IS_SRGB) light=1.055*pow(max(light,vec3(.00001)),vec3(1./2.4))-.055;
    return mix(harbour_reflected_light(direction),light,.83);
}

float jamb_reeds(float position, float start, float end, float pitch, float fw) {
    float inside=smoothstep(start-pitch*.22,start,position)*(1.-smoothstep(end,end+pitch*.22,position));
    return inside*sin(TAU*(position-start)/pitch)*(1.-smoothstep(.14,.72,fw/pitch));
}

void exchange_surface(vec2 bay_uv, vec3 p, vec3 n, vec3 eye, float exposure,
        out vec3 dye, out vec3 shaped, out float rough, out float metal, out vec3 reflected) {
    vec2 metres=bay_uv*vec2(12.2,7.5);
    vec2 fw=max(fwidth(metres),vec2(.0001));
    // The master's .98 m slabs sit in 14 mm beds; alternate courses start with a half block.
    float base=p.y>16.614?16.614:(p.y>9.798?9.798:0.);
    float row=floor((p.y-base-.003)/.994);
    vec2 cut_metres=vec2(metres.x+mod(row,2.)*.91,p.y-base-.003);
    vec2 units=cut_metres/vec2(1.82,.994), local=fract(units);
    vec2 edges=min(local,1.-local)*vec2(1.82,.994);
    vec2 joints=(1.-smoothstep(vec2(.003,.004),vec2(.008,.011)+.5*fw,edges))
        *(1.-smoothstep(vec2(.022),vec2(.075),fw));
    float seam=max(joints.x,joints.y);
    vec2 lot=fract(floor(units)*vec2(.618,.414)+floor(units.yx)*vec2(.271,.733));
    vec2 sample_uv=metres/.65+vec2(lot.x,.73*lot.x);
    vec2 dx=dFdx(metres)/.65, dy=dFdy(metres)/.65;
    vec4 clay=textureGrad(exchange_ironspot,sample_uv,dx,dy);
    vec2 slope=textureGrad(exchange_stock,sample_uv,dx,dy).ba*2.-1.;
    vec2 lip=(1.-smoothstep(vec2(.003),vec2(.026)+.4*fw,edges))*sign(.5-local)
        *(1.-smoothstep(vec2(.012),vec2(.06),fw));
    vec3 tangent=normalize(vec3(n.z,0.,-n.x));
    float reeds=0.;
    if(n.x<-.9 && p.y<8.) {
        reeds=jamb_reeds(p.z,.47,.84,.050,fw.x)+jamb_reeds(p.z,-3.94,-3.65,.11,fw.x);
    } else if(n.x>.9) {
        reeds=-jamb_reeds(-p.z,.70,.82,.074,fw.x);
    }
    shaped=normalize(n+tangent*(slope.x*.19+reeds*.56-.27*lip.x)+vec3(0.,slope.y*.19-.27*lip.y,0.));
    dye=clay.rgb*(.91+.18*lot.x)*mix(.84,1.,exposure)*(1.-.36*seam);
    rough=mix(clay.a,.66,seam); metal=0.;
    float rim=1.-clamp(dot(eye,shaped),0.,1.);
    reflected=exchange_sky(reflect(-eye,shaped),2.+4.*rough)*(.035+.22*rim*rim)*mix(.62,1.,exposure)*(1.-seam);
}

// Object-space stock follows the rebated frame through its face, return and soffit.
vec2 turned_stock(vec3 p, vec3 n, float repeat_size) {
    vec3 weights=pow(abs(n),vec3(4.));
    weights/=max(dot(weights,vec3(1.)),.0001);
    return texture(exchange_stock,p.zy/repeat_size).rg*weights.x
         + texture(exchange_stock,p.xz/repeat_size).rg*weights.y
         + texture(exchange_stock,p.xy/repeat_size).rg*weights.z;
}

void exchange_hardware(vec3 p, vec3 n, vec3 eye, vec3 pigment, int kind, vec2 uv, float sky,
        out vec3 dye, out vec3 shaped, out float rough, out float metal, out vec3 reflected) {
    bool roll=kind==5 && uv.y< -49.99;
    bool lapis=kind==3;
    float stock;
    if(roll) stock=texture(exchange_stock,vec2(uv.x,-50.-uv.y)/.417).g;
    else {
        vec2 measured=turned_stock(p,n,lapis?.435:.266);
        stock=lapis?measured.r:measured.g;
    }
    float variation=clamp((stock-.502)*2.,-.50,.50);
    vec3 bronze=harbour_pigment(vec3(.886,.702,.416));
    dye=(roll?bronze:pigment)*(1.+variation*(lapis?.90:.25));
    if(lapis && pigment.b>pigment.r*1.55) {
        dye=harbour_pigment(vec3(.122,.247,.435)*(1.+variation));
    } else if(kind==4) {
        dye=harbour_pigment(vec3(.682,.694,.678)*(1.+variation));
    }
    shaped=n;
    metal=lapis?.28:(roll?.91:(kind==4?.67:.62));
    rough=clamp((lapis?.265:(roll?.30:(kind==4?.31:.36)))-variation*(lapis?.16:.12),.18,.50);
    // The curved operator's lantern is an amber, reeded screen behind the external rods.
    bool lantern=kind==5 && !roll && p.y>3.39 && p.y<7.85 && p.z>.79 && p.x<.76 && abs(n.y)<.38 && pigment.r>pigment.b*1.85;
    if(lantern) {
        vec2 radial=p.xz-vec2(-.785,3.085);
        float angle=atan(radial.y,max(.0001,-radial.x));
        float station=p.z<3.085?p.z-.84:(p.x<-.785?2.245+1.29*angle:2.245+1.29*PI*.5+p.x+.785);
        vec3 pane=n;
        if(p.z>3.085 && p.x<-.785) pane=normalize(vec3(radial.x,0.,radial.y));
        vec3 across=vec3(pane.z,0.,-pane.x);
        float pitch=.115;
        float width=clamp(fwidth(station)/pitch,.001,1.);
        float phase=fract(station/pitch+.5)-.5;
        float rod=(1.-smoothstep(.075,.075+width,abs(phase)))*(1.-smoothstep(.28,.75,width));
        float barrel=clamp(phase/.091,-.97,.97);
        vec3 nickel_normal=normalize(pane*sqrt(1.-barrel*barrel)+across*barrel);
        vec3 glaze_normal=normalize(pane+across*sin(TAU*phase)*.12*(1.-smoothstep(.21,.67,width)));
        shaped=normalize(mix(glaze_normal,nickel_normal,rod));
        // Transmitted daylight and the second row of brass ribs are behind the outer nickel.
        // Sampling along the view gives the two layers parallax around the corner.
        float internal=station+.076*dot(eye,across)/max(dot(eye,pane),.28);
        float ribs=abs(fract(internal/.095+.5)-.5);
        float through=1.-(1.-smoothstep(.065,.065+width,ribs))*.49*(1.-smoothstep(.25,.68,width));
        vec3 sunset=exchange_sky(reflect(-eye,glaze_normal),1.5);
        float glass_light=clamp(dot(sunset,vec3(.27,.56,.17)),.08,1.25);
        vec3 amber=harbour_pigment(mix(vec3(.64,.37,.15),vec3(.96,.79,.52),.36+.47*through));
        dye=mix(amber,harbour_pigment(vec3(.68,.69,.68)*(1.+.35*variation)),rod);
        metal=mix(.19,.67,rod); rough=mix(.235,.29,rod);
        float rim=pow(1.-clamp(dot(eye,pane),0.,1.),2.);
        reflected=amber*(.17+.56*glass_light)*through
            +mix(sunset*(.27+.22*rim),exchange_sky(reflect(-eye,nickel_normal),1.8)*.77,rod)*mix(.77,1.,sky);
        return;
    }
    float rim=1.-clamp(dot(eye,shaped),0.,1.);
    vec3 tint=mix(vec3(1.),dye,.64*metal);
    float gloss=lapis?.16:.60;
    reflected=exchange_sky(reflect(-eye,shaped),1.1+4.4*rough)*tint*(gloss+(.16+.15*metal)*rim*rim)*mix(.55,1.,sky);
    dye*=mix(.87,1.,sky);
}
