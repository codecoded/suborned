// Left half: sixteen horizontal sections of the room's stationary irradiance.
// Right half: glossy and satin responses of its clerestory, lamps and soffit.
uniform sampler2D archive_light : filter_linear, repeat_disable;

vec3 archive_slice(vec2 xy,float layer){
    vec2 tile=vec2(mod(layer,4.)*32.,floor(layer*.25)*64.);
    return texture(archive_light,(tile+vec2(1.5)+xy*vec2(29.,61.))/256.).rgb;
}

vec3 archive_fill(vec3 p){
    vec2 uv=clamp((p.xz-vec2(-8.55,-24.60))/vec2(17.10,21.20),0.,1.);
    float y=clamp(p.y,0.,15.);
    return mix(archive_slice(uv,floor(y)),archive_slice(uv,min(15.,floor(y)+1.)),fract(y));
}

vec3 archive_reflect(vec3 r,float rough){
    vec2 uv=vec2(atan(r.x,r.z)/TAU+.5,acos(clamp(r.y,-1.,1.))/PI);
    uv=(.5+uv*127.)/256.+vec2(.5,0.);
    vec3 colour=mix(texture(archive_light,uv).rgb,texture(archive_light,uv+vec2(0.,.5)).rgb,smoothstep(.19,.55,rough));
    return 2.4*colour*colour;
}
