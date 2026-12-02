shader_type sky;
uniform sampler2D daylight : filter_linear_mipmap, repeat_enable;
uniform sampler2D harbour : source_color, filter_linear_mipmap, repeat_disable;
uniform sampler2D reflections : source_color, filter_linear_mipmap, repeat_enable;

void sky() {
    float y = EYEDIR.y;
    // The static panorama includes the cloud light and sun glow. Filter in its
    // stored range, then restore the highlight headroom before the display grade.
    float half_texel = .5 / float(textureSize(daylight,0).y);
    vec2 sky_uv = vec2(SKY_COORDS.x,clamp(SKY_COORDS.y,half_texel,1.-half_texel));
    vec3 air = texture(daylight,sky_uv).rgb * 1.6;
    float bearing = fract(SKY_COORDS.x+.25)-.5;
    // Two mirrored shore tiles meet continuously on the far side of the panorama.
    float azimuth = bearing*(2.5-2.*bearing*bearing)+.5;
    float u = mix(fract(azimuth),1.-fract(azimuth),mod(floor(azimuth),2.));
    float level = clamp((y+.028)/.24,0.,1.);
    vec4 town = texture(harbour,vec2(u,1.-level));
    float band = smoothstep(-.036,-.026,y)*(1.-smoothstep(.211,.225,y));
    air = mix(air,mix(town.rgb,air,.24),town.a*band);
    if (AT_CUBEMAP_PASS) {
        air = mix(air,texture(reflections,SKY_COORDS).rgb,.24*(1.-smoothstep(-.2,.28,y)));
    }
    COLOR = air;
}
