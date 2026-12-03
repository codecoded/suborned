shader_type spatial;
render_mode diffuse_burley,specular_schlick_ggx;
#include "res://records/luminaire.gdshaderinc"
#include "res://records/lyric_wall_light.gdshaderinc"
uniform sampler2D colour_sheet : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D relief_sheet : filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D streets : filter_linear_mipmap,repeat_enable;
uniform sampler2D stage_playbill : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
varying flat int stock;
varying flat int light_zone;
varying vec3 building_point;
void vertex() {
    stock=int(UV2.x*16.0); light_zone=int(UV2.y*16.0);
    wall_light_uv=CUSTOM0.xy;
    building_point=VERTEX;
}
void fragment() {
    if (light_zone == 14) {
        fit_luminaire(UV,normalize(mat3(INV_VIEW_MATRIX)*NORMAL),normalize(mat3(INV_VIEW_MATRIX)*VIEW),
                streets,OUTPUT_IS_SRGB,ALBEDO,EMISSION,ROUGHNESS,METALLIC);
    } else if (stock == 20) {
        ALBEDO=texture(stage_playbill,UV).rgb;
        ROUGHNESS=.86;
        SPECULAR=.18;
    } else {
    vec2 uv=UV, dx=dFdx(UV), dy=dFdy(UV);
    if(stock<8) {
        vec2 origin=vec2(float(stock%4),float(stock/4))*256., size=vec2(256.);
        if(stock==3) {origin=vec2(512.,256.);size=vec2(128.);}
        if(stock==5) {origin=vec2(640.,256.);size=vec2(128.);}
        if(stock==6) {origin=vec2(512.,384.);size=vec2(128.);}
        if(stock==7) {
            origin=vec2(768.,0.);size=vec2(256.,512.);
            if(light_zone!=11) {uv.y*=.5;dx.y*=.5;dy.y*=.5;}
        }
        uv=(origin+vec2(6.5)+fract(uv)*(size-13.))/1024.;
        dx*=(size-13.)/1024.;dy*=(size-13.)/1024.;
    }
    vec3 dye=textureGrad(colour_sheet,uv,dx,dy).rgb;
    vec3 grain=textureGrad(relief_sheet,uv,dx,dy).rgb;
    ALBEDO=dye;NORMAL_MAP=vec3(grain.rg,1.);NORMAL_MAP_DEPTH=stock==8?.78:.38;
    ROUGHNESS=grain.b;
    bool hardware=stock==16 || stock==17;
    bool varnish=stock==18 || stock==19 || (stock==7 && light_zone==11);
    if(stock==0 || stock==4 || stock==2 || hardware || varnish) {
        vec2 slope=grain.rg*2.-1.;
        if(stock==16) {
            // A brake-formed sheet bows slightly between its fasteners. Spread the street highlight across the brushing.
            vec2 panel=(uv*1024.-vec2(262.5))/vec2(243.,115.);
            slope+=vec2(.16*(panel.x-.5)+.061*sin(4.2*panel.x+.56*panel.y),.115*(.5-panel.y));
        }
        vec3 surface=(hardware || varnish)?normalize(NORMAL + (TANGENT*slope.x + BINORMAL*slope.y)*(hardware?.43:.18)):NORMAL;
        vec3 n=normalize(mat3(INV_VIEW_MATRIX)*surface);
        vec3 eye=normalize(mat3(INV_VIEW_MATRIX)*VIEW);
        vec3 ray=reflect(-eye,n);
        vec2 pano=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-.999,.999))/PI);
        float blur=(hardware || varnish)?clamp(.8+grain.b*5.,1.2,4.4):(stock==2?2.15:2.9);
        vec3 encoded=textureLod(streets,pano,blur).rgb;
        vec3 reflected=4.*encoded*encoded;
        if(OUTPUT_IS_SRGB) reflected=1.055*pow(max(reflected,vec3(.00001)),vec3(1./2.4))-.055;
        float fres=pow(1.-clamp(dot(n,eye),0.,1.),3.);
        METALLIC=stock==2?.13:.44;
        EMISSION=reflected*(stock==2?vec3(.082,.046,.044):vec3(.19,.166,.123))*(.72+1.10*fres);
        if(hardware) {
            METALLIC=stock==17?.80:.67;
            NORMAL_MAP_DEPTH=.66;
            ROUGHNESS=clamp(grain.b,.20,.57);
            vec3 alloy=stock==17?vec3(.40,.30,.16):vec3(.33,.30,.251);
            EMISSION=reflected*alloy*(.75+.81*fres);
            vec2 bearing=normalize(ray.xz+vec2(.0001));
            // A tall sunlit return opposite the entrance is reflected along the curved grip and folded sheet.
            float angular=max(dot(bearing,vec2(-.864,-.504)),0.);
            float ribbon=pow(angular,stock==16?28.:22.)*smoothstep(-.90,-.28,ray.y)*(1.-smoothstep(.62,.95,ray.y));
            if(stock==17) {
                ALBEDO=mix(dye,vec3(dot(dye,vec3(.30,.59,.11))),light_zone==13?.66:.27);
                EMISSION+=vec3(.58,.49,.36)*ribbon;
                if(light_zone==13) {
                    ROUGHNESS=.19;METALLIC=.79;EMISSION+=vec3(.093,.085,.067)+reflected*.10;
                }
            }
            if(stock==16) {
                // Broad satin reflection of the opposite sunlit frontage, integrated across the brushed lobe.
                float frontage=max(dot(normalize(ray.xz+vec2(.0001)),vec2(-.474,-.881)),0.);
                float skyband=exp(-abs(ray.y+.16)*3.5)*pow(frontage,9.);
                EMISSION+=vec3(.36,.32,.24)*skyband+vec3(.36,.33,.27)*ribbon;
                ALBEDO=mix(dye,vec3(dot(dye,vec3(.30,.59,.11))),.28);
            }
        } else if(varnish) {
            METALLIC=0.;
            SPECULAR=.56;
            EMISSION=reflected*(stock==18?.067:.023)*(.35+1.35*fres);
            if(stock==18) {
                float gloss=pow(max(dot(normalize(ray.xz+vec2(.0001)),vec2(-.864,-.504)),0.),22.);
                EMISSION+=vec3(.105,.085,.080)*gloss*(1.-smoothstep(.66,.95,ray.y));
            }
        }
        if(light_zone==6) {
            ALBEDO=mix(dye,vec3(dot(dye,vec3(.30,.59,.11))),.43)*.86;
            METALLIC=.63;ROUGHNESS=.245+.09*(grain.b-.28);
            // Two broad reflection bands from the street panorama and the sunlit horizon.
            float horizon=exp(-abs(ray.y-.18)*6.);
            EMISSION=reflected*vec3(.32,.294,.258)*(.8+.46*fres)+vec3(.12,.103,.076)*horizon;
        }
    }
    if(light_zone==1) { ALBEDO*=.88;EMISSION+=vec3(.23,.137,.061)*dye; }
    if(light_zone==2 && stock==5) {
        float facing=max(dot(normalize(NORMAL),normalize(VIEW)),0.);
        ALBEDO=vec3(.98,.88,.70);
        EMISSION=mix(vec3(.48,.31,.16),vec3(1.14,.88,.58),smoothstep(.05,.97,facing));
    }
    if(light_zone==12 && stock==6) {
        vec2 q=(UV-vec2(.48,.37))*vec2(2.55,8.2);
        float glow=exp(-dot(q,q));
        float spill=exp(-1.6*length((UV-vec2(.48,.38))*vec2(1.3,2.2)));
        ALBEDO=dye*vec3(.46,.31,.18);
        EMISSION=vec3(.25,.108,.025)*spill+vec3(1.03,.66,.25)*glow;
    }
    if(light_zone==9) {
        ALBEDO*=vec3(.40,.53,.67);
        ROUGHNESS=.15;METALLIC=.28;
        EMISSION*=1.65;
    }
    if(light_zone==10) {
        // Lap joints across mineral roofing rolls. Derivative filtering keeps the seams quiet at squad zoom.
        vec2 course=vec2(UV.x/5.9+.37*mod(floor(UV.y/1.68),3.),UV.y/1.68);
        vec2 edge=abs(fract(course+.5)-.5);
        vec2 seam=1.-smoothstep(vec2(.0015),vec2(.005,.014)+fwidth(UV)/vec2(5.9,1.68),edge);
        vec3 mineral=vec3(dot(dye,vec3(.30,.59,.11)))*vec3(.91,.97,1.02);
        ALBEDO=mix(dye,mineral,.78)*(1.-.12*max(seam.x,seam.y));
        ROUGHNESS=.75;
    }
    if(light_zone==3) { EMISSION+=dye*vec3(.64,.38,.16); }
    if(light_zone==4) { EMISSION+=vec3(.14,.096,.047)*dye; }
    if(light_zone==7) {
        float s=UV.x/1.32;
        float seam=1.-smoothstep(.003,.013+fwidth(s),abs(fract(s+.5)-.5));
        ALBEDO*=1.-.16*seam;
    }
    if(light_zone==8) {
        float u=UV.x-.5;
        float fall=exp(-1.7*UV.y-3.1*u*u/(.12+UV.y));
        ALBEDO*=vec3(.85,.72,.62);
        EMISSION=dye*vec3(.76,.46,.23)*(.22+.78*fall);
    }
    if(light_zone==15) {
        // Champagne soffit receives each nearby bowl. UVs are metres from the socket row.
        float u=abs(UV.x);
        float across=min(min(u,abs(u-.66)),abs(u-1.29));
        float gap=max(0.,length(vec2(across,UV.y))-.150);
        float wash=1./(1.+gap*gap*28.);
        float contact=smoothstep(.0,.049,gap);
        ALBEDO=mix(vec3(.205,.137,.076),vec3(.42,.297,.17),grain.b)*(.64+.36*contact);
        METALLIC=.45; ROUGHNESS=.37;
        EMISSION+=vec3(.326,.227,.121)*wash*(.44+.56*contact);
    }
    if(light_zone==16) {
        // Folded panels return into the claret lip. UVs follow their length and depth in metres.
        float across=UV.x/1.18;
        float edge=abs(fract(across+.5)-.5);
        float joint=1.-smoothstep(.002,.005+fwidth(across),edge);
        float fold=1.-smoothstep(.004,.018+fwidth(across),edge);
        float lip=1.-smoothstep(.007,.040+fwidth(UV.y),abs(UV.y-1.21));
        float value=dot(dye,vec3(.25,.62,.13));
        ALBEDO=mix(dye,vec3(value),.42)*vec3(.98,.965,.93)*(1.-.37*joint-.14*lip);
        ROUGHNESS=.44+.19*joint;
        METALLIC=.19;
        EMISSION+=vec3(.033,.025,.016)*(fold-joint);
    }
    if(stock==1 && wall_light_uv.x>0.) {
        vec3 facing=normalize(mat3(INV_VIEW_MATRIX)*NORMAL);
        if(abs(facing.y)<.4) {
            float along=dot(building_point.xz,normalize(vec2(facing.z,-facing.x)));
            vec2 coursing=vec2(along/1.68+mod(floor((building_point.y+.21)/.82),2.)*.5,(building_point.y+.21)/.82);
            vec2 edge=abs(fract(coursing+.5)-.5);
            vec2 joint=1.-smoothstep(vec2(.001),vec2(.0035)+fwidth(coursing),edge);
            float mortar=max(joint.x,joint.y)*(1.-smoothstep(.045,.16,max(fwidth(along),fwidth(building_point.y))));
            ALBEDO*=1.-.14*mortar;
            ROUGHNESS+=.09*mortar;
        }
    }
    if(wall_light_uv.x>0.) theatre_irradiance(ALBEDO,EMISSION,AO);
    }
}
