// The back wall is recessed behind the signed bay, with a ceiling and a return wall.
// Only fixed, opaque upper-floor glazing uses this. The café has a real interior.
uniform sampler2D room_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;

vec3 room_view(vec3 eye, vec3 normal, vec2 bay, vec2 address, out float glow){
    vec2 unit=fract(bay);
    vec3 across=normalize(vec3(-normal.z,0.,normal.x));
    float cosine=max(dot(eye,normal),.12);
    vec2 slope=-vec2(dot(eye,across)*.28,eye.y*.43)/cosine;
    vec2 travel=(step(vec2(0.),slope)-unit)/
        (mix(vec2(-1.),vec2(1.),step(vec2(0.),slope))*max(abs(slope),vec2(.0001)));
    float depth=clamp(min(travel.x,travel.y),0.,1.);
    vec2 room_uv=clamp(unit+slope*depth,vec2(.012),vec2(.988));
    float id=mod(dot(address,vec2(1.,3.))+floor(address.x/3.),4.);
    vec2 quarter=vec2(mod(id,2.),floor(id*.5));
    vec2 tex_uv=(quarter+vec2(room_uv.x,1.-room_uv.y))*.5;
    vec3 back=textureGrad(room_atlas,tex_uv,.5*dFdx(bay),.5*dFdy(bay)).rgb;
    float return_wall=1.-smoothstep(.91,1.,depth);
    vec3 plaster=mix(vec3(.17,.16,.12),vec3(.29,.225,.135),step(travel.y,travel.x));
    vec3 room=mix(back,plaster*mix(.50,.90,depth),return_wall*.82);
    // A narrow glazing bar and rubber gasket stay on the actual facade as the camera moves.
    float edge=min(unit.x,1.-unit.x);
    float frame=(1.-smoothstep(.009,.017+min(fwidth(bay.x),.04),edge))
        *(1.-smoothstep(.065,.21,fwidth(bay.x)));
    glow=(.09+.16*smoothstep(.25,.75,max(back.r,back.g)))*(1.-return_wall)*(1.-frame);
    return mix(room,vec3(.18,.225,.209),frame);
}
