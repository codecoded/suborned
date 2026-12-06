shader_type spatial;
render_mode unshaded, fog_disabled, shadows_disabled, depth_test_inverted, depth_draw_never, cull_back;

uniform vec4 ink : source_color = vec4(.035,.19,.22,1.);
uniform vec4 edge : source_color = vec4(1.,.84,.46,1.);

void vertex(){
    // Keep the screen footprint but pull the test plane ahead of the actor's own skin.
    vec4 view=MODELVIEW_MATRIX*vec4(VERTEX,1.);
    view.xyz*=1.-min(.22,.62/max(.01,-view.z));
    POSITION=PROJECTION_MATRIX*view;
    // Through-wall squad ink only appears on the tactical camera (layer 20).
    if ((CAMERA_VISIBLE_LAYERS & (1u << 19u)) == 0u) POSITION = vec4(2.,2.,0.,1.);
}
void fragment(){
    float rim=1.-abs(dot(normalize(NORMAL),normalize(VIEW)));
    ALBEDO=mix(ink.rgb,edge.rgb,smoothstep(.14,.78,rim));
    ALPHA=.85;
}
