shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D print_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D finish_sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D street_sky : filter_linear_mipmap, repeat_enable;
uniform sampler2D passenger_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D dial_print : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D public_craft : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D craft_response : filter_linear_mipmap_anisotropic, repeat_disable;
#include "res://records/architectural_finish.gdshaderinc"
// The same civil minute drives both faces and the journal.
uniform vec4 clock_hands = vec4(.3090,-.9511,.5878,-.8090);
varying flat int finish;
varying flat float metal;
varying float bounce;
varying vec3 local_point;
vec2 hand_offset(vec2 uv,vec2 direction) {
    return vec2(direction.y*uv.x+direction.x*uv.y,direction.y*uv.y-direction.x*uv.x);
}
void vertex() {
    finish=int(UV2.x*16.);
    metal=UV2.y;
    bounce=clamp((fract(UV2.x*16.)-.125)/.75,0.,1.);
    if(finish==13 || finish==14) {
        vec2 dir=finish==13?clock_hands.xy:clock_hands.zw;
        vec2 rest=finish==13?vec2(.309017,-.951057):vec2(.587785,-.809017);
        vec2 handed=vec2(metal>.5?1.:-1.,1.);
        vec2 painted=(UV*1024.-vec2(finish==13?453.5:133.5,5.5))/vec2(53.,85.);
        vec2 offset=vec2((painted.x-.5)*.10,(.87-painted.y)*.5);
        VERTEX.xy+=(hand_offset(offset,dir)-hand_offset(offset,rest))*handed;
        vec2 rel=vec2(dir.x*rest.y-dir.y*rest.x,dot(dir,rest));
        NORMAL.xy=hand_offset(NORMAL.xy*handed,rel)*handed;
    }
    local_point=VERTEX;
}
float hand_ink(vec2 point, vec2 direction, float reach, float width, float aa) {
    float along=dot(point,direction);
    float across=abs(dot(point,vec2(-direction.y,direction.x)));
    float tip=1.-.82*smoothstep(reach*.60,reach,along);
    float edge=max(across-width*tip,max(-along-.049,along-reach));
    return 1.-smoothstep(-aa,aa,edge);
}
float rib(float phase, float thickness) {
    float aa=clamp(fwidth(phase),.001,.30);
    return (1.-smoothstep(thickness,thickness+aa,abs(fract(phase+.5)-.5)))*(1.-smoothstep(.16,.36,aa));
}
vec3 street_gloss(vec3 ray,float level){
    vec2 env=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-.9999,.9999))/PI);
    vec3 encoded=textureLod(street_sky,env,level).rgb;
    vec3 light=4.*encoded*encoded;
    if(OUTPUT_IS_SRGB) light=1.055*pow(max(light,vec3(.00001)),vec3(1./2.4))-.055;
    return mix(harbour_reflected_light(ray),light,.83);
}
void fragment() {
    vec3 ink;
    bool excursion=UV.x<-.5;
    vec2 craft_uv=vec2(-1.-UV.x,UV.y);
    if(excursion) ink=texture(public_craft,craft_uv).rgb;
    else if(finish==6 || finish==15) ink=texture(dial_print,(UV*1024.-vec2(773.5,233.5))/245.).rgb;
    else if(finish==13 || finish==14) ink=finish==13?vec3(.245,.163,.080):vec3(.105,.175,.201);
    else if(finish==7) ink=texture(passenger_map,(UV*1024.-vec2(5.5,499.5))/vec2(373.,335.)).rgb;
    else ink=texture(print_sheet,UV).rgb;
    vec4 surface=excursion ? texture(craft_response,craft_uv) : texture(finish_sheet,UV);
    vec3 n=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
    vec3 eye=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
    vec3 ray=reflect(-eye,n);
    float rim=1.-clamp(dot(eye,n),0.,1.);
    ALBEDO=ink; NORMAL_MAP=vec3(surface.rg,1.); ROUGHNESS=surface.b;
    AO=surface.a; METALLIC=metal; EMISSION=ink*bounce*vec3(.43,.28,.13);
    if(excursion) {
        AO=1.; METALLIC=surface.a;
        NORMAL_MAP.x=1.-NORMAL_MAP.x; // The U sentinel reverses the imported tangent.
        EMISSION+=street_gloss(ray,2.6)*(.025+.085*rim*rim);
    }
    if(finish==1) EMISSION=ink*1.7;
    if(finish==3) EMISSION=ink*.09;
    if(finish==4 || finish==8) {
        // Backlit opaline fascia held by brass hems, including its returns.
        float height=local_point.y<2.89 ? .61 : clamp((local_point.y-3.078)/.264,0.,1.);
        float crown=sin(height*PI);
        vec3 opal=finish==8 ? ink*vec3(1.07,.999,.86) : ink;
        ALBEDO=opal; ROUGHNESS=.30;
        EMISSION=opal*vec3(.39,.33,.223)*(.70+.63*crown);
    } else if(finish==2 || finish==9 || finish==11 || finish==12) {
        vec3 dye,shaped,sheen;float rough,m;
        if(finish>=11) {
            // Each pressed fin has a shallow convex face inside its actual rolled edge.
            float start=finish==11?919.5:869.5;
            float across=clamp((UV.x*1024.-start)/39.,0.,1.)*2.-1.;
            vec3 axis=abs(n.x)>.64?vec3(0.,0.,1.):vec3(1.,0.,0.);
            n=normalize(n+(axis-n*dot(axis,n))*across*.23);
        }
        clad_surface(local_point,n,eye,ink,finish==9?1:3,1.,UV,dye,shaped,rough,m,sheen);
        ALBEDO=dye; NORMAL=normalize(mat3(VIEW_MATRIX)*shaped); ROUGHNESS=rough;
        if(finish!=9) {
            vec3 r=reflect(-eye,shaped);
            vec3 glint=street_gloss(r,2.2);
            float street_band=exp(-abs(r.y+.095+.065*r.x)*8.);
            EMISSION=sheen*.53+glint*(.14+.28*rim*rim)+vec3(.96,.69,.42)*street_band*.064+dye*vec3(.17,.075,.035);
            METALLIC=.035;
        }
    } else if(finish==5) {
        // Reeds bend the reflected sky. A second set of bars seen behind the
        // amber cast glass shifts as the observer moves along the platform.
        bool end=abs(n.x)>.82;
        vec2 lens=end?local_point.zy:vec2(local_point.x,local_point.y);
        float flutes=lens.x*(end?13.:9.5);
        float resolvable=1.-smoothstep(.16,.50,fwidth(flutes));
        vec3 axis=end?vec3(0.,0.,1.):vec3(1.,0.,0.);
        vec3 bent=normalize(n+axis*sin(flutes*TAU)*.048*resolvable);
        vec3 r=reflect(-eye,bent);
        float bars=end ? rib((lens.x+.10*dot(eye,axis))*2.4,.018) : rib((local_point.x+2.80)/.644,.023);
        float inner=end ? rib(atan(max(.001,local_point.y-3.82),local_point.z+.22)*1.91,.019) :
                          rib((lens.x+.19*dot(eye,axis))/.644,.023);
        float crown=clamp((local_point.y-3.82)/.57,0.,1.);
        vec3 through=street_gloss(normalize(-eye+.16*bent+axis*.051*sin(flutes*TAU)*resolvable),2.4);
        float transmit_light=clamp(dot(through,vec3(.28,.54,.18)),0.,1.15);
        float transmission=(.39+.35*crown+.33*transmit_light)*(1.-.61*bars)*(1.-.37*inner);
        vec3 amber=mix(vec3(.27,.11,.034),vec3(1.,.74,.35),transmission);
        ALBEDO=mix(ink,amber,.77);
        METALLIC=.04; ROUGHNESS=.185;
        EMISSION=amber*vec3(.70,.53,.29)*transmission+street_gloss(r,1.4)*(.22+.48*rim*rim);
    } else if(finish==10) {
        float cross=clamp((UV.x*1024.-517.5)/47.,0.,1.);
        float core=1.-pow(abs(2.*cross-1.),2.);
        ALBEDO=ink;
        EMISSION=ink*vec3(.90,.77,.54)*(.42+.68*core);
    } else if(finish==13 || finish==14) {
        NORMAL_MAP=vec3(.5,.5,1.); AO=1.; ROUGHNESS=.27; METALLIC=.63;
        float facet=clamp(dot(n,normalize(vec3(-.61,.67,.44)))*.5+.5,0.,1.);
        ALBEDO=ink*mix(.65,1.12,facet);
        EMISSION=street_gloss(ray,1.6)*ink*(.10+.51*facet*facet);
    } else if(finish==6 || finish==15) {
        vec2 d=(UV*1024.-vec2(773.5,233.5))/245.-.5; d.y=-d.y;
        float aa=clamp(length(fwidth(d))*.46,.0015,.036);
        float hours=hand_ink(d,clock_hands.xy,.253,.018,aa);
        float minutes=hand_ink(d,clock_hands.zw,.386,.0115,aa);
        vec2 shadow_point=d-vec2(.010,-.016);
        float shadow=max(hand_ink(shadow_point,clock_hands.xy,.253,.019,aa+.006),
                         hand_ink(shadow_point,clock_hands.zw,.386,.012,aa+.006));
        vec3 face=ink*(1.-.28*shadow);
        if(finish==6) {
            face=mix(face,vec3(.095,.076,.065),hours);
            float spine=hand_ink(d,clock_hands.xy,.177,.004,aa);
            face=mix(face,vec3(.68,.48,.225),spine*.85);
            face=mix(face,vec3(.068,.112,.13),minutes);
            face=mix(face,vec3(.70,.50,.24),1.-smoothstep(.018-aa,.022+aa,length(d)));
        }
        vec3 lens_normal=normalize(NORMAL+.66*(TANGENT*d.x+BINORMAL*d.y));
        vec3 crystal=reflect(-eye,normalize(mat3(INV_VIEW_MATRIX)*lens_normal));
        float radius=length(d);
        float inner_rim=smoothstep(.406,.485,radius);
        ALBEDO=face*(1.-.17*inner_rim);
        EMISSION=face*vec3(.47,.40,.27)+street_gloss(crystal,1.65)*(.078+.14*rim+.035*inner_rim);
        ROUGHNESS=.205; METALLIC=.03;
    } else if(metal>.65) {
        vec3 tint=ink/max(max(ink.r,ink.g),max(.01,ink.b));
        ROUGHNESS=clamp(surface.b,.17,.39);
        EMISSION+=street_gloss(ray,.95+ROUGHNESS*2.)*tint*(.63+.31*rim);
    }
}
