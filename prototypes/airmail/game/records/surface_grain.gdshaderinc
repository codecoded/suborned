// Linear data. One lookup for near material detail; every slot has 16 wrapping gutter texels.
uniform sampler2D grain_sheet : filter_linear_mipmap_anisotropic, repeat_disable;

vec4 material_grain(int kind, vec2 metres) {
    vec2 origin=vec2(384.,256.), size=vec2(96.,64.);
    float density=640., mean_rough=.46;
    if (kind==8) {
        origin=vec2(0.); size=vec2(224.); density=1050.; mean_rough=.82;
    } else if (kind==12) {
        origin=vec2(256.,0.); size=vec2(224.); density=820.; mean_rough=.43;
    } else if (kind==9) {
        origin=vec2(0.,256.); size=vec2(352.,224.); density=320.; mean_rough=.465;
    } else if (kind==10) {
        origin=vec2(384.,352.); density=150.; mean_rough=.52;
    } else if (kind==11) {
        origin=vec2(384.,448.); size=vec2(96.,32.); density=1800.; mean_rough=.82;
    }
    // One physical texel density on both axes, including the long walnut rectangle.
    vec2 texels=metres*density;
    vec2 dx=dFdx(metres)*density, dy=dFdy(metres)*density;
    float footprint=max(length(dx),length(dy));
    vec4 average=vec4(.5,.5,.5,mean_rough);
    if (footprint>=24.) return average;
    float scale=min(1.,12./max(footprint,.001))/512.;
    vec2 uv=(origin+16.+mod(texels,size))/512.;
    // Tone gets the independent alpha block. Return the shared RG/brightness/roughness convention.
    vec4 skin=textureGrad(grain_sheet,uv,dx*scale,dy*scale).rgab;
    return mix(skin,average,smoothstep(10.,24.,footprint));
}
