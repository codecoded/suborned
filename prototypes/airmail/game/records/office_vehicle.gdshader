shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform vec4 enamel : source_color = vec4(.16,.57,.53,1.);
uniform sampler2D street_reflection : source_color, filter_linear_mipmap, repeat_enable;
varying vec3 local_pos;
void vertex() { local_pos = VERTEX; }
void fragment() {
    int finish = int(UV.x*8.);
    vec3 paint = enamel.rgb;
    float stripe = smoothstep(.045,.012,abs(local_pos.y-.31));
    if (local_pos.y < .30) paint = mix(paint,vec3(.81,.71,.51),.86);
    paint = mix(paint,vec3(.75,.80,.74),stripe);
    float metal = .21;
    float rough = .35;
    if (finish == 1) {
        paint = mix(vec3(.12,.23,.25),vec3(.48,.59,.60),.5+.45*NORMAL.y);
        paint += texture(street_reflection,vec2(local_pos.z*.08+.5,.4)).rgb*.16;
        rough = .23;
    } else if (finish == 2) {
        paint = vec3(.76,.79,.76); metal = .50; rough = .25;
    } else if (finish == 3) {
        paint = vec3(.90,.56,.24); EMISSION = paint*.18;
    }
    if (local_pos.y < -.19 && finish == 0) paint = vec3(.10,.12,.12);
    ALBEDO = paint;
    METALLIC = metal;
    ROUGHNESS = rough;
}
