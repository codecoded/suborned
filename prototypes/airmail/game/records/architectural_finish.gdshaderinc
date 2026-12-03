// Kiln-fired coping, enamel skins, sawn ashlar and drawn metal share one sheet.
// The mesh supplies finish and local sky visibility. Texture coordinates are metres.
#include "res://records/surface_grain.gdshaderinc"
uniform sampler2D citrus_leaves : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D architectural_sheet : filter_linear_mipmap_anisotropic, repeat_disable;

vec3 harbour_pigment(vec3 colour) {
    if (OUTPUT_IS_SRGB) return colour;
    return mix(colour/12.92,pow((colour+.055)/1.055,vec3(2.4)),step(vec3(.04045),colour));
}

// Rolling stock and guideways retain the four-bit finish code written by the massing exporter.
int railway_finish_id(float packed) {
    return int(round(packed * 16.0));
}

void construction_grade(float packed, out int kind, out float exposure) {
    int code=int(round(packed*255.0));
    if (code < 192) {
        kind=code/32; exposure=float(code%32)/31.;
    } else {
        kind=6+(code-192)/16; exposure=float(code%16)/15.;
    }
}

// A soft street horizon supplies the broad reflected band on enamel and gilt
// even under a canopy. The building geometry and daylight still shape the direct highlight.
vec3 harbour_reflected_light(vec3 ray) {
    float horizon=ray.y+.054*ray.x-.026*ray.z;
    vec3 apron=mix(vec3(.29,.176,.088),vec3(.052,.060,.075),smoothstep(-.42,-.065,horizon));
    vec3 sky=mix(vec3(.90,.905,.85),vec3(.30,.48,.66),smoothstep(.07,.79,horizon));
    return mix(apron,sky,smoothstep(-.044,.099,horizon));
}

vec4 physical_finish(int kind, vec2 metres) {
    vec2 repeat_size=kind==1 ? vec2(6.4,2.88) : kind==2 ? vec2(3.9,2.4) : kind==3 ? vec2(3.6,2.72) : vec2(.91,.53);
    vec2 cell=kind==1 ? vec2(0.) : kind==2 ? vec2(1.,0.) : kind==3 ? vec2(0.,1.) : vec2(1.);
    vec2 coord=metres/repeat_size;
    vec2 dx=dFdx(coord)*496., dy=dFdy(coord)*496.;
    float footprint=max(length(dx),length(dy));
    // The old masonry sheet has an eight-texel gutter. Retire its fine joints
    // to the measured tile average before the next atlas cell enters the mip.
    vec2 average=kind==1?vec2(.515,.501):kind==2?vec2(.521,.261):kind==3?vec2(.491,.238):vec2(.497,.303);
    vec4 flat_value=vec4(.5,.5,average);
    if(footprint>=15.) return flat_value;
    float scale=min(1.,6./max(footprint,.001))/1024.;
    return mix(textureGrad(architectural_sheet,cell*.5+8./1024.+fract(coord)*(496./1024.),dx*scale,dy*scale).rgab,
               flat_value,smoothstep(6.,15.,footprint));
}

void clad_surface(vec3 position, vec3 n, vec3 eye, vec3 pigment, int kind, float openness, vec2 surface_uv,
        out vec3 dye, out vec3 normal, out float rough, out float metallic, out vec3 reflected) {
    float shelter=mix(.57,1.,openness);
    dye=pigment;
    normal=n; rough=.66; metallic=0.; reflected=vec3(0.);
    bool horizontal=abs(n.y)>.70;
    vec3 u=horizontal ? vec3(1.,0.,0.) : abs(n.x)>abs(n.z) ? vec3(0.,0.,sign(n.x)) : vec3(sign(n.z),0.,0.);
    vec3 v=horizontal ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
    vec2 metres=vec2(dot(position,u),dot(position,v));
    if (kind==7) {
        vec2 uv=abs(n.y)>.66 ? position.xz : abs(n.z)>abs(n.x) ? position.xy : position.zy;
        vec3 leaves=texture(citrus_leaves,uv/.86).rgb;
        dye=leaves*mix(vec3(.65,.72,.61),vec3(1.14,1.17,.98),openness)*(.71+pigment.g*.85);
        rough=.69;
    } else {
        bool grain=kind==0 || kind==6 || kind==8 || kind==9;
        int grain_kind=kind;
        bool valance=kind==8 && surface_uv.y <= -1.12 && surface_uv.y > -1.9;
        if ((kind==8 || kind==9) && (surface_uv.y < -1.9 || valance)) {
            // Pattern coordinates follow each cut of cloth or timber in local metres.
            metres=vec2(surface_uv.x,-2.-surface_uv.y);
            if (valance) {
                float from_edge=-1.125-surface_uv.y;
                metres.y=from_edge-.004;
                if(from_edge>=.004 && from_edge<.004+32./1800. && fwidth(from_edge)<.005) {
                    grain_kind=11;
                }
            }
            if (kind==9 && metres.x < -.5) {
                grain_kind=10;
                metres.x=-1.-metres.x;
            }
            vec3 px=dFdx(position),py=dFdy(position);
            vec2 sx=dFdx(metres),sy=dFdy(metres);
            float det=sx.x*sy.y-sx.y*sy.x;
            if(abs(det)>1e-10) {
                u=normalize((px*sy.y-py*sx.y)*sign(det));
                v=normalize((py*sx.x-px*sy.x)*sign(det));
            }
        }
        vec4 skin;
        if (grain) skin=material_grain(grain_kind,metres);
        else skin=physical_finish(kind,metres);
        float strength=kind==1?.46:kind==2?.38:kind==3?.49:kind==8?.38:kind==9?.45:.23;
        vec3 slope=(u-n*dot(u,n))*(skin.r*2.-1.)+(v-n*dot(v,n))*(skin.g*2.-1.);
        normal=normalize(n+strength*slope);
        float tone=skin.b-.50;
        dye*=vec3(1.)+tone*(kind==1 ? vec3(.79,.96,1.13) : kind==9 ? vec3(1.30,1.45,1.58) : vec3(.83));
        rough=skin.a;
        // Splashback at street height. The same stock that marked the panel breaks
        // its tide line. Upper storeys and horizontal gloss do not take the ground stain.
        if(kind<=3 || kind==6) {
            float foot = (1.-smoothstep(.06,.55+.34*tone,position.y))*(1.-smoothstep(.20,.70,abs(n.y)));
            float deposit = foot*clamp(.48-.94*tone,.20,.77);
            dye *= vec3(1.)-deposit*vec3(.46,.49,.55);
            rough = mix(rough,.73,deposit);
        }
        if(kind==1 || kind==6) {
            dye*=vec3(1.035,.995,.941);
        } else if (kind==8) {
            reflected=pigment*(.012+.26*smoothstep(.1,.8,-n.y));
        } else if(kind>=2 && kind<=5) {
            metallic=kind>=4?.78:.035;
            vec3 ray=reflect(-eye,normal);
            float rim=1.-max(dot(eye,normal),0.);
            vec3 radiance=harbour_reflected_light(ray);
            if(kind>=4) {
                vec3 tint=kind==5 ? vec3(1.,.76,.45) : vec3(.88,.96,1.);
                reflected=radiance*tint*(.43+.27*rim);
            } else {
                reflected=radiance*(kind==3?.14:.076)*(.55+1.75*rim*rim);
            }
        }
    }
    if(kind==0 || kind==1 || kind==6 || kind==8) {
        // Solid masonry and soffits receive cool open sky and a warmer return from the pavement.
        // The geometric bake distinguishes a sheltered wall head from an exposed face at the same height.
        float pocket=1.-smoothstep(.07,.96,openness);
        float lower=clamp(.22-.78*n.y,0.,1.);
        vec3 pigment_before_shade=dye;
        dye*=mix(vec3(1.),vec3(.61,.68,.77),pocket*(.76+.24*lower));
        float street_edge=lower*openness*(.30+.70*openness);
        reflected+=pigment_before_shade*vec3(.112,.078,.043)*street_edge;
    } else {
        dye*=mix(.86,1.,openness);
    }
    reflected*=shelter;
}
