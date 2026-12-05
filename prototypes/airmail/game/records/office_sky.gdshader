shader_type sky;
uniform sampler2D daylight : filter_linear_mipmap, repeat_enable;
uniform sampler2D reflections : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D orbits : filter_linear_mipmap, repeat_disable;

// Tangent plane in a fixed world direction. The depth of all three bodies is
// astronomical: orbiting a building changes its silhouette against them.
vec4 body(vec3 ray, vec3 centre, vec2 span, vec4 tile) {
    float front = dot(ray,centre);
    if (front < .94) { return vec4(0.); }
    vec3 right = normalize(cross(centre,vec3(0.,1.,0.)));
    vec3 up = cross(right,centre);
    vec2 uv = .5+vec2(dot(ray,right),-dot(ray,up))/(2.*front*span);
    if (any(lessThanEqual(uv, vec2(0.))) || any(greaterThanEqual(uv, vec2(1.)))) { return vec4(0.); }
    return texture(orbits,tile.xy+uv*tile.zw);
}

void sky() {
    float y = EYEDIR.y;
    // The static panorama includes the cloud light and sun glow. Filter in its
    // stored range, then restore the highlight headroom before the display grade.
    float half_texel = .5 / float(textureSize(daylight,0).y);
    vec2 sky_uv = vec2(SKY_COORDS.x,clamp(SKY_COORDS.y,half_texel,1.-half_texel));
    vec4 weather = texture(daylight,sky_uv);
    vec3 air = weather.rgb * 1.6;
    if (EYEDIR.x < -.63 && y > .12) {
        // Bearings from the Crown Avenue approach. Keep the terminal crown in
        // the clear patch of sky between the rings, moon and orbital habitat.
        vec4 ink = body(EYEDIR,normalize(vec3(-.884,.398,.245)),vec2(.26,.17333),vec4(0.,0.,.75,1.));
        ink += body(EYEDIR,normalize(vec3(-.839,.536,-.094)),vec2(.040),vec4(.75,0.,.25,.5));
        ink += body(EYEDIR,normalize(vec3(-.812,.296,-.503)),vec2(.054),vec4(.75,.5,.25,.5));
        air = mix(air,air*.60+ink.rgb*.87,ink.a*(1.-weather.a)*.89);
    }
    // The panorama and orbital artwork store display-referred colour above white.
#if CURRENT_RENDERER != RENDERER_COMPATIBILITY
    air = mix(air / 12.92, pow((air + 0.055) / 1.055, vec3(2.4)), step(vec3(0.04045), air));
#endif
    if (AT_CUBEMAP_PASS) {
        air = mix(air,texture(reflections,SKY_COORDS).rgb,.24*(1.-smoothstep(-.2,.28,y)));
    }
    COLOR = air;
}
