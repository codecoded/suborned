// XYZ axes match the 1 m ray-baked grid in author/bake_arcade.py.
uniform sampler3D arcade_field : filter_linear, repeat_disable;
uniform sampler3D court_field : filter_linear, repeat_disable;
uniform bool has_court = false;
varying vec3 surface_world;
varying vec3 surface_normal;

vec4 local_irradiance(vec3 position, vec3 normal) {
    vec3 receiver = position + normalize(normal) * .38;
    vec3 p = receiver - vec3(-24.0, 0.22, -8.0);
    vec3 size = vec3(50.0, 12.0, 20.0);
    // Fade at the sides and top. Ground sits directly on the bottom row.
    vec3 edge = min(p, size - 1.0 - p);
    float interior = smoothstep(0.0, 2.0, min(min(edge.x,edge.z),size.y-1.0-p.y));
    vec4 open_sky = vec4(0.,0.,0.,1.);
    vec4 field = open_sky;
    if (interior > 0.) {
        field = mix(open_sky,texture(arcade_field,(p+.5)/size),interior);
    }
    if (has_court && receiver.z < .5) {
        vec3 q = receiver - vec3(-24.,.22,-29.);
        vec3 extent = vec3(50.,12.,31.);
        vec3 margin = min(q,extent-1.-q);
        float weight = smoothstep(0.,2.,min(min(margin.x,margin.z),extent.y-1.-q.y));
        if (weight > 0.) {
            field = mix(field,texture(court_field,(q+.5)/extent),weight);
        }
    }
    return field;
}
