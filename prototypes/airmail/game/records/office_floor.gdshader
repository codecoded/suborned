shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D flecks : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grain : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D marbling : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool terrazzo = false;
varying vec3 metres;
varying vec3 face;

void vertex() {
    metres = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    face = normalize(MODEL_NORMAL_MATRIX*NORMAL);
}

float joint(vec2 within,vec2 footprint) {
    vec2 edge = .5-abs(fract(within)-.5);
    vec2 w = max(footprint,vec2(.0001));
    vec2 mask = 1.-smoothstep(vec2(.003)-w*.5,vec2(.003)+w*.5,edge);
    mask = mix(mask,vec2(.006),smoothstep(vec2(.17),vec2(.7),w));
    return max(mask.x,mask.y);
}

void fragment() {
    bool top = face.y>.6;
    vec2 p = top ? metres.xz : vec2(abs(face.z)>abs(face.x) ? metres.x : metres.z,metres.y);
    vec4 mineral = texture(grain,p/.71);
    if (terrazzo) {
        vec3 chips = texture(flecks,p/.78).rgb;
        float seam = joint(p/1.32,fwidth(p/1.32));
        vec3 binder = vec3(.72,.60,.47)*(.39+1.09*chips);
        ALBEDO = mix(binder,vec3(.57,.42,.26),seam);
        ROUGHNESS = .34+.09*mineral.a;
        METALLIC = .62*seam;
    } else {
        vec2 tile = floor(p/.61);
        vec2 uv = (mod(tile.x+tile.y,2.)<1. ? p : p.yx)/2.15;
        vec2 dx = dFdx(p)/2.15, dy = dFdy(p)/2.15;
        bool turned = mod(tile.x+tile.y,2.)>=1.;
        float swirl = textureGrad(marbling,uv,turned?dx.yx:dx,turned?dy.yx:dy).r;
        float band = mod(tile.x+2.*tile.y,5.);
        vec3 body = band<1. ? vec3(.34,.22,.154) : vec3(.30,.315,.195);
        float seam = joint(p/.61,fwidth(p/.61));
        ALBEDO = body*(.66+.73*swirl)*(1.-.25*seam);
        ROUGHNESS = .46+.14*swirl;
    }
    if (top) NORMAL = normalize(mat3(VIEW_MATRIX)*normalize(face+vec3(mineral.r-.5,0.,mineral.g-.5)*.11));
}
