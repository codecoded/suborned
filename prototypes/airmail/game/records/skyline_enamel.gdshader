shader_type spatial;
render_mode diffuse_lambert, specular_schlick_ggx;
uniform bool civic_slots = false;
uniform sampler2D finishes : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D streets : source_color, filter_linear_mipmap, repeat_enable;
uniform vec4 gold : source_color = vec4(.95,.755,.306,1.);
uniform vec4 ivory : source_color = vec4(.93,.855,.72,1.);
uniform vec4 nickel : source_color = vec4(.76,.81,.81,1.);
uniform vec4 glass : source_color = vec4(.24,.405,.47,1.);
uniform vec4 bronze : source_color = vec4(.40,.26,.16,1.);
varying vec3 paint;
varying float rough;
varying float metal;
varying float slot;
varying vec3 facing;
varying vec3 world;
void vertex() {
    int kind = civic_slots ? int(UV2.x*16.) : int(UV.x*8.);
    slot=float(kind);
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    facing=MODEL_NORMAL_MATRIX*NORMAL;
    paint = COLOR.rgb;
    if (OUTPUT_IS_SRGB) { paint = pow(max(paint,vec3(0.)),vec3(1./2.2)); }
    rough=.61; metal=.045;
    if (civic_slots) {
        if (kind==2) { paint=gold.rgb; metal=.52; rough=.30; }
        else if (kind==3) { paint=nickel.rgb; metal=.56; rough=.28; }
        else if (kind==7) { paint=glass.rgb; metal=.27; rough=.25; }
        else if (kind==4) { paint=bronze.rgb; metal=.25; rough=.42; }
        else if (kind==1) { paint=vec3(.18,.38,.42); metal=.20; rough=.39; }
        else if (kind==6) { rough=.37; metal=.15; }
        else { paint*=ivory.rgb; }
    } else {
        if (kind==2) { rough=.30; metal=.51; }
        else if (kind==1) { rough=.28; metal=.27; }
        else if (kind==4 || kind==7) { rough=.37; metal=.13; }
    }
}
float ruled(float p, float thickness) {
    float width=max(fwidth(p),.001);
    float line=.5-abs(fract(p)-.5);
    return (1.-smoothstep(thickness,thickness+width,line))*(1.-smoothstep(.19,.49,width));
}
void fragment() {
    vec3 shade=paint;
    vec3 n=normalize(facing);
    if (!civic_slots && (slot==2. || slot==7. || slot==1.)) {
        vec2 plate=UV2*vec2(40.,23.);
        float seam=max(ruled(plate.x,.010),ruled(plate.y,.014));
        vec2 texture_uv=plate*.37;
        // The kit's brushed nickel tile supplies the fine roughness break-up;
        // the baked world reflection gives the observation windows a horizon.
        vec3 grain=textureGrad(finishes,vec2(.751,.001)+.248*fract(texture_uv),
                .248*dFdx(texture_uv),.248*dFdy(texture_uv)).rgb;
        vec3 ray=reflect(normalize(world-CAMERA_POSITION_WORLD),n);
        vec2 reflection_uv=vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-1.,1.))/PI);
        vec3 reflected=textureLod(streets,reflection_uv,slot==1. ? 1.8 : 3.7).rgb;
        if (slot==2.) {
            float flute=.5+.5*cos(TAU*plate.x);
            shade*=.76+.23*flute*(1.-smoothstep(.17,.52,fwidth(plate.x)))+.12*grain.g;
            shade=mix(shade,reflected*(.55+.64*paint),.29)-shade*.14*seam;
        } else if (slot==7.) {
            shade*=.93+.13*grain.r-.19*seam;
            shade=mix(shade,reflected*vec3(.81,.42,.31),.13);
        } else { shade=mix(shade,reflected*vec3(.78,.86,.92),.57); }
    }
    ALBEDO = shade;
    METALLIC = metal;
    ROUGHNESS = rough;
}
