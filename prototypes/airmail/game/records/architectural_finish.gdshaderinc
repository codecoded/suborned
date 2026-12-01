// Kiln-fired coping, enamel skins, sawn ashlar and drawn metal share one sheet.
// The mesh supplies finish and local sky visibility. Texture coordinates are metres.
uniform sampler2D citrus_leaves : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D architectural_sheet : filter_linear_mipmap_anisotropic, repeat_disable;

vec3 harbour_pigment(vec3 colour) {
    if (OUTPUT_IS_SRGB) return colour;
    return mix(colour/12.92,pow((colour+.055)/1.055,vec3(2.4)),step(vec3(.04045),colour));
}

void construction_grade(float packed, out int kind, out float exposure) {
    int code=int(round(packed*255.0));
    kind=code/32;
    exposure=float(code%32)/31.;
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
    const float span=496./1024.;
    return textureGrad(architectural_sheet,cell*.5+8./1024.+fract(coord)*span,dFdx(coord)*span,dFdy(coord)*span);
}

void clad_surface(vec3 position, vec3 n, vec3 eye, vec3 pigment, int kind, float openness,
        out vec3 dye, out vec3 normal, out float rough, out float metallic, out vec3 reflected) {
    float shelter=mix(.57,1.,openness);
    dye=pigment;
    normal=n; rough=.66; metallic=0.; reflected=vec3(0.);
    if(kind>=1 && kind<=6) {
        bool horizontal=abs(n.y)>.70;
        vec3 u=horizontal ? vec3(1.,0.,0.) : abs(n.x)>abs(n.z) ? vec3(0.,0.,sign(n.x)) : vec3(sign(n.z),0.,0.);
        vec3 v=horizontal ? vec3(0.,0.,1.) : vec3(0.,1.,0.);
        vec4 skin=physical_finish(kind==6?1:kind,vec2(dot(position,u),dot(position,v)));
        float strength=kind==1?.46:kind==6?.15:kind==2?.38:kind==3?.49:.23;
        // Project the slopes onto the existing smooth normal at a curved fascia.
        vec3 slope=(u-n*dot(u,n))*(skin.r*2.-1.)+(v-n*dot(v,n))*(skin.g*2.-1.);
        normal=normalize(n+strength*slope);
        float tone=skin.b-.50;
        dye*=vec3(1.)+tone*(kind==1 ? vec3(.79,.96,1.13) : kind==6 ? vec3(.31,.37,.46) : vec3(.83));
        rough=skin.a;
        if(kind==1 || kind==6) {
            dye*=vec3(1.035,.995,.941);
            if(kind==6) rough=.61;
        } else {
            metallic=kind>=4?.78:.035;
            vec3 ray=reflect(-eye,normal);
            float rim=1.-max(dot(eye,normal),0.);
            vec3 radiance=harbour_reflected_light(ray);
            if(kind>=4){
                vec3 tint=kind==5 ? vec3(1.,.76,.45) : vec3(.88,.96,1.);
                reflected=radiance*tint*(.43+.27*rim);
            }else{
                reflected=radiance*(kind==3?.14:.076)*(.55+1.75*rim*rim);
            }
        }
    }
    if(kind==7 && pigment.g>pigment.r && pigment.g>pigment.b) {
        vec2 uv=abs(n.y)>.66 ? position.xz : abs(n.z)>abs(n.x) ? position.xy : position.zy;
        vec3 leaves=texture(citrus_leaves,uv/1.7).rgb;
        dye=leaves*mix(vec3(.65,.72,.61),vec3(1.14,1.17,.98),openness)*(.71+pigment.g*.85);
        rough=.69;
    }
    if(kind==7 && pigment.r>pigment.g && pigment.r>.68 && pigment.b<pigment.g*.75) {
        vec2 thread=position.xz*145.;
        vec2 screen=1.-smoothstep(vec2(.15),vec2(.65),fwidth(thread));
        dye*=1.+dot(cos(thread*TAU)*screen,vec2(.023));
        // Transmitted sun through warm cloth keeps the underside luminous at street height.
        reflected+=pigment*mix(.035,.32,smoothstep(.1,.8,-n.y));
        rough=.87;
    }
    dye*=mix(.86,1.,openness);
    reflected*=shelter;
}
