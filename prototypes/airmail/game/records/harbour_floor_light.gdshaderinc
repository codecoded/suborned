// Encoded linear light; neither of these samplers is an sRGB colour texture.
uniform sampler2D floor_indirect : filter_linear, repeat_disable;
uniform sampler2D floor_radiance : filter_linear, repeat_disable;
uniform vec4 light_regions[5];
uniform vec3 probe_minimum[9];
uniform vec3 probe_maximum[9];
uniform vec3 probe_origins[9];
uniform float indirect_weight : hint_range(0.,1.) = .84;
uniform float reflection_weight : hint_range(0.,1.) = 1.;
uniform bool street_enabled = false;
uniform sampler2D street_image : filter_linear, repeat_disable;
uniform mat4 street_projector;
uniform float street_depth = 76.;

const int CROWN_CIRCUS = 2; // Region order follows the baked district charts.
const vec4 FLOOR_CHARTS[5] = {
    vec4(0.,0.,1024.,512.), vec4(1024.,0.,512.,256.), vec4(1536.,0.,512.,256.),
    vec4(1024.,256.,512.,256.), vec4(1536.,256.,512.,256.)
};

int floor_region(vec2 p) {
    for (int i=0; i<5; i++) {
        vec4 b = light_regions[i];
        if (all(greaterThanEqual(p,b.xy)) && all(lessThanEqual(p,b.xy+b.zw))) return i;
    }
    return -1;
}

vec4 indirect_light(vec3 p, int region) {
    vec4 chart = FLOOR_CHARTS[region];
    vec4 bounds = light_regions[region];
    float level = p.y < 3. ? 0. : (p.y < 16. ? 1. : (p.y < 30. ? 2. : 3.));
    vec2 local = (p.xz - bounds.xy) / bounds.zw;
    vec2 texel = chart.xy + vec2(0.,level*512.) + 4. + local*(chart.zw-8.);
    vec3 code = texture(floor_indirect,texel/2048.).rgb;
    float height = level==0. ? 0. : (level==1. ? 9.43 : (level==2. ? 24. : 36.));
    return vec4(2.*code*code,indirect_weight*(1.-smoothstep(1.5,3.,abs(p.y-height))));
}

vec2 pack_octahedron(vec3 direction) {
    vec3 p = direction / dot(abs(direction),vec3(1.));
    if (p.z < 0.) p.xy = (1.-abs(p.yx))*mix(vec2(-1.),vec2(1.),step(vec2(0.),p.xy));
    return p.xy*.5+.5;
}

vec3 radiance_band(int probe, float band, vec2 uv) {
    // First and last texel centres of the 156x156 inner image. Two guard texels on every side.
    vec2 pixel = vec2(float(probe),band)*160. + 2.5 + uv*155.;
    vec3 code = texture(floor_radiance,pixel/vec2(2240.,800.)).rgb;
    return 4.*code*code;
}

vec4 local_radiance(vec3 p, vec3 reflected, float roughness, int region) {
    if (reflection_weight <= 0.) return vec4(0.);
    int probe = region+4;
    if (region==0) {
        if (p.y>3.) probe=4;
        else if (p.z>13.) probe=2;
        else if (p.x>22.) probe=3;
        else probe = p.x < -30. ? 0 : 1;
    }
    vec3 low = probe_minimum[probe];
    vec3 high = probe_maximum[probe];
    vec3 inside = min(p-low,high-p);
    float boundary = min(min(inside.x,inside.z),min(high.y-p.y,8.*(p.y-low.y+.27)));
    float weight = smoothstep(0.,2.,boundary);
    // Intersect the ray leaving the tile with its local room, then look up the hit from the capture.
    vec3 positive = step(vec3(0.),reflected);
    vec3 safe_ray = max(abs(reflected),vec3(.0001)) * mix(vec3(-1.),vec3(1.),positive);
    vec3 distances = (mix(low,high,positive)-p)/safe_ray;
    float t = max(0.,min(min(distances.x,distances.y),distances.z));
    vec3 direction = normalize(p+t*reflected-probe_origins[probe]);
    if (boundary < 0.) {
        probe = 9+region;
        direction = reflected;
        weight = .90*smoothstep(0.,2.5,-boundary);
    }
    vec2 uv = pack_octahedron(direction);
    float band = clamp(roughness/.12,0.,1.) + clamp((roughness-.12)/.16,0.,1.)
        + clamp((roughness-.28)/.27,0.,1.) + clamp((roughness-.55)/.45,0.,1.);
    vec3 light = mix(radiance_band(probe,floor(band),uv),radiance_band(probe,min(floor(band)+1.,4.),uv),fract(band));
    return vec4(light,weight*reflection_weight);
}

vec4 street_radiance(vec4 baked,vec3 p,vec3 n,float roughness,float polish,int region) {
    if (!street_enabled || region==CROWN_CIRCUS || reflection_weight<=0. || p.y>1.25 || polish<.06 || roughness>.54) return baked;
    // Reproject world space with the matrix from the last capture, also while the player turns.
    vec4 clip = street_projector*vec4(p+vec3(n.x,0.,n.z)*.65,1.);
    if (clip.w<.1 || clip.w>=street_depth) return baked;
    vec2 uv = clip.xy/clip.w*vec2(.5,-.5)+.5;
    vec2 border = min(uv,1.-uv);
    float edge = smoothstep(0.,.04,min(border.x,border.y))*(1.-smoothstep(street_depth-5.,street_depth,clip.w));
    if (edge==0.) return baked;
    vec4 sample_colour = texture(street_image,uv);
    if (roughness>.14) {
        vec2 spread = vec2(roughness*roughness*24.)/vec2(textureSize(street_image,0));
        sample_colour = (sample_colour*2. + texture(street_image,uv+spread) + texture(street_image,uv-spread)
            + texture(street_image,uv+vec2(-spread.x,spread.y)) + texture(street_image,uv+vec2(spread.x,-spread.y)))/6.;
    }
    float cover = edge*sample_colour.a*polish*(1.-smoothstep(.22,.54,roughness));
    // The low exposure preserves bright glazing in an 8-bit Compatibility render target.
    vec3 c = sample_colour.rgb/max(sample_colour.a,.01);
    vec3 linear_light = mix(c/12.92,pow(max((c+.055)/1.055,vec3(0.)),vec3(2.4)),step(vec3(.04045),c))/.32;
    float a = mix(baked.a,1.,cover);
    return vec4((baked.rgb*baked.a*(1.-cover)+linear_light*cover)/max(a,.0001),a);
}
