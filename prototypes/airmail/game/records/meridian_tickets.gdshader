shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D print_sheet : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D finish_sheet : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D street_sky : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D passenger_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
// Directions on the dial, supplied by the same civil clock as the journal.
uniform vec4 clock_hands = vec4(.3090,-.9511,.5878,-.8090);
varying flat int finish;
varying flat float metal;
varying float bounce;
void vertex() {
    finish = int(UV2.x * 16.0);
    metal = UV2.y;
    bounce = clamp((fract(UV2.x*16.)-.125)/.75,0.,1.);
}
float hand_coverage(vec2 point, vec2 direction, float reach, float width, float aa) {
    float along = clamp(dot(point,direction),-.041,reach);
    return 1.-smoothstep(width-aa,width+aa,length(point-direction*along));
}
void fragment() {
    // The two mounted prints and the reader share the same station lettering.
    vec3 ink;
    if (finish == 7) {
        vec2 map_uv = (UV*1024.-vec2(5.5,499.5))/vec2(373.,335.);
        ink = texture(passenger_map,map_uv).rgb;
    } else {
        ink = texture(print_sheet,UV).rgb;
    }
    vec4 surface = texture(finish_sheet,UV);
    ALBEDO = ink;
    NORMAL_MAP = vec3(surface.rg,1.);
    ROUGHNESS = surface.b;
    AO = surface.a;
    METALLIC = metal;
    EMISSION = ink*bounce*vec3(.43,.28,.13);
    if (finish == 1) EMISSION = ink * 1.7; // Opal lenses in the soffit and desk lamps.
    if (finish == 3) EMISSION = ink * .09;
    if (finish == 4) EMISSION = ink * vec3(.36,.29,.20);
    // Use the existing static Harbour panorama on polished finishes. No extra camera.
    if (finish == 2 || finish == 5 || metal > .7) {
        vec3 ray = mat3(INV_VIEW_MATRIX)*reflect(-VIEW,normalize(NORMAL));
        vec2 env_uv = vec2(atan(ray.z,ray.x)/TAU+.5,acos(clamp(ray.y,-1.,1.))/PI);
        vec3 street = textureLod(street_sky,env_uv,2.0+ROUGHNESS*2.).rgb;
        float rim = pow(1.-clamp(dot(VIEW,NORMAL),0.,1.),3.);
        if (finish == 5) {
            float crown = max(0.,(mat3(INV_VIEW_MATRIX)*NORMAL).y);
            ALBEDO = mix(ink,street*vec3(1.,.79,.50),.12+.34*rim);
            EMISSION = ink*vec3(.38,.22,.09)+vec3(.115,.061,.013)*crown;
        } else if (finish == 2) {
            ALBEDO = mix(ink,street,.047+.18*rim);
        } else {
            ALBEDO = mix(ink,street*ink,.31+.16*rim);
            EMISSION += street*ink*(.09+rim*.13);
        }
    }
    if (finish == 6) {
        vec2 dial = (UV*1024.-vec2(773.5,233.5))/245.-.5;
        dial.y = -dial.y;
        float aa = clamp(length(fwidth(dial))*.42,.0015,.035);
        float hands = max(hand_coverage(dial,clock_hands.xy,.265,.019,aa),
                          hand_coverage(dial,clock_hands.zw,.385,.014,aa));
        ALBEDO = mix(ink,vec3(.026,.021,.020),hands);
        EMISSION = ALBEDO*vec3(.30,.24,.15);
    }
}
