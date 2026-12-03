// Five inside faces and one furniture layer per sealed room. The player's view ray
// starts on the window and can hit the sides, back, ceiling or floor independently.
uniform sampler2D room_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

vec4 room_surface(float face, float room, vec2 st, vec2 dx, vec2 dy, bool retail) {
    vec2 grid = vec2(6., retail ? 6. : 4.);
    float texel = retail ? 1./256. : 1./192.;
    // Both stocked pages reserve 1/32 of each tile at every edge.
    float inset = .03125 + .5*texel;
    vec2 uv = (vec2(face,room)+inset+clamp(st,0.,1.)*(1.-2.*inset))/grid;
    return textureGrad(room_atlas,uv,dx*.9375/grid,dy*.9375/grid);
}

vec3 window_interior(vec3 eye, vec3 normal, vec2 bay, vec2 address, bool retail, out float glow) {
    // A trade occupies two shop windows. Sightlines cross their common centre mullion.
    vec2 room_bay = vec2(retail ? bay.x*.5 : bay.x,bay.y);
    vec2 start = fract(room_bay);
    // The signed bay coordinate and its horizontal axis must agree on opposite façades.
    vec3 across = vec3(normal.z,0.,-normal.x)/max(length(normal.xz),.001);
    vec2 slope = -vec2(dot(eye,across)*(retail ? .34 : .68),eye.y*.77)/max(dot(eye,normal),.035);
    vec2 boundary = mix(start,1.-start,step(vec2(0.),slope));
    vec2 times = boundary/max(abs(slope),vec2(.00001));
    float depth = min(1.,min(times.x,times.y));
    vec2 hit = start+depth*slope;
    float face = 0.;
    vec2 st = vec2(hit.x,1.-hit.y);
    if (depth<1.) {
        if (times.x<times.y) {
            face = slope.x<0.?1.:2.;
            st = vec2(slope.x<0.?depth:1.-depth,1.-hit.y);
        } else {
            face = slope.y>0.?3.:4.;
            st = vec2(hit.x,depth);
        }
    }
    float id = mod(dot(address,vec2(1.,3.))+floor(address.x/3.),4.);
    float pair = 2.*mod(floor(room_bay.x),3.);
    if (retail) {
        float horizontal=clamp(hit.x,0.,.99999)*2.;
        id=pair+floor(horizontal);
        if(face==0. || face>=3.) st.x=fract(horizontal);
    }
    // Differentiate the continuous window coordinates, before room/face changes.
    // Neighbouring bays therefore cannot select each other's atlas mip level.
    vec2 dx = dFdx(bay), dy = dFdy(bay);
    vec3 room = room_surface(face,id,st,dx,dy,retail).rgb;
    float counter_depth = retail ? .42 : .48;
    if (depth>counter_depth) {
        vec2 mid = start+counter_depth*slope;
        if(retail) {
            float horizontal=clamp(mid.x,0.,.99999)*2.;
            id=pair+floor(horizontal);
            mid.x=fract(horizontal);
        }
        vec4 furniture = room_surface(5.,id,vec2(mid.x,1.-mid.y),dx,dy,retail);
        room = mix(room,furniture.rgb,furniture.a);
    }
    float edge=min(fract(bay.x),1.-fract(bay.x));
    float frame=(1.-smoothstep(.009,.017+min(fwidth(bay.x),.04),edge))
        *(1.-smoothstep(.065,.21,fwidth(bay.x)));
    glow=(.08+.16*smoothstep(.30,.77,max(room.r,room.g)))*(1.-frame);
    return mix(room,vec3(.18,.225,.209),frame);
}

vec3 room_view(vec3 eye, vec3 normal, vec2 bay, vec2 address, out float glow) {
    return window_interior(eye,normal,bay,address,false,glow);
}
