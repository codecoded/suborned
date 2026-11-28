shader_type spatial;
render_mode diffuse_burley;
varying vec3 at;
void vertex() { at = (MODEL_MATRIX*vec4(VERTEX,1.)).xyz; }
void fragment() {
    vec2 grain_uv = at.xz*vec2(23.1,19.7);
    float ripple = sin(grain_uv.x+sin(grain_uv.y))*.17;
    float page = at.y*174.+ripple;
    float crease = (1.-smoothstep(.04,.20,abs(fract(page)-.5))) * (1.-smoothstep(.17,.70,fwidth(page)));
    float bundle = sin(at.y*49.+.28*sin(grain_uv.x))*.5+.5;
    ALBEDO = mix(vec3(.46,.404,.293),vec3(.65,.612,.475),bundle*.41+.26)*(1.-.43*crease);
    ROUGHNESS = .91;
}
