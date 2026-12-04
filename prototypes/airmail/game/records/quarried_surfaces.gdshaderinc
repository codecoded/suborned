// The layout map records which slab or inlay is here. This stock supplies the
// actual mineral at a physical scale, including when one layout texel spans 5 cm.
uniform sampler2D quarry : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

vec4 quarry_cut(vec2 metres, vec2 dx, vec2 dy, vec2 offset, bool terrazzo) {
    float span = terrazzo ? .86 : 1.86;
    vec2 size = vec2(1024.,512.);
    vec2 texels = metres / span * 480.;
    vec2 origin = vec2(terrazzo ? 528. : 16.,16.);
    vec2 gx = dx * (480./span), gy = dy * (480./span);
    float footprint = max(length(gx),length(gy));
    vec3 average = terrazzo ? vec3(.326,.290,.255) : vec3(.867,.762,.596);
    if (!OUTPUT_IS_SRGB) average=pow((average+.055)/1.055,vec3(2.4));
    float neutral = terrazzo ? .48 : .40;
    // Filter towards the calibrated average before the adjacent swatch can bleed.
    float fade = smoothstep(8.,25.,footprint);
    if (fade >= 1.) return vec4(vec3(1.),neutral);
    vec2 uv = (origin + fract(texels/480.+offset)*480.)/size;
    float limit = min(1.,10./max(.001,footprint));
    vec4 stock = textureGrad(quarry,uv,gx/size*limit,gy/size*limit);
    return mix(vec4(stock.rgb/average,stock.a),vec4(vec3(1.),neutral),fade);
}

vec2 flag_offset(vec2 metres, vec2 size) {
    vec2 course = floor(metres / size);
    return fract(course*vec2(.431,.713)+course.yx*vec2(.294,.377));
}
